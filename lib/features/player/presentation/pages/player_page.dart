import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:window_manager/window_manager.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/platform.dart';
import '../../data/engine/hybrid_engine.dart';
import '../../domain/services/media_engine.dart';
import '../../domain/entities/playback.dart';
import '../bloc/player_bloc.dart';
import '../widgets/player_controls.dart';
import '../widgets/video_surface.dart';

/// Player em tela cheia. Teclas:
/// Espaço/Enter play-pause · ←/→ ±10 s (Shift ±30 s) · ↑/↓ troca canal (ao vivo)
/// N/P próximo/anterior · A áudio · L legenda · F tela cheia · Esc sair.
class PlayerPage extends StatefulWidget {
  const PlayerPage({super.key, required this.request});

  final PlaybackRequest request;

  static Future<void> open(BuildContext context, PlaybackRequest request) =>
      Navigator.of(context).push(
        PageRouteBuilder<void>(
          pageBuilder: (_, _, _) => PlayerPage(request: request),
          transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
        ),
      );

  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> {
  final MediaEngine _engine = getIt<MediaEngine>();
  late final PlayerBloc _bloc = getIt<PlayerBloc>(param1: _engine);
  final _focusNode = FocusNode();

  Timer? _hideTimer;
  bool _controlsVisible = true;
  bool _fullScreen = false;

  @override
  void initState() {
    super.initState();
    _bloc.add(PlayerStarted(widget.request));
    _scheduleHide();
    if (!isDesktop) {
      // Celular: vídeo deitado e sem barras do sistema.
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _focusNode.dispose();
    if (_fullScreen) windowManager.setFullScreen(false);
    if (!isDesktop) {
      SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    // Fecha o bloc (salva progresso) antes de liberar a engine.
    _bloc.close().whenComplete(_engine.dispose);
    super.dispose();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _bloc.state.playing) setState(() => _controlsVisible = false);
    });
  }

  Offset? _doubleTapAt;

  void _toggleControls() {
    if (isDesktop || !_controlsVisible) {
      _showControls();
      return;
    }
    _hideTimer?.cancel();
    setState(() => _controlsVisible = false);
  }

  /// Desktop: tela cheia. Celular: toque duplo na esquerda/direita volta ou
  /// avança 10 s; no meio, pausa.
  void _onDoubleTap() {
    if (isDesktop) {
      _toggleFullScreen();
      return;
    }
    final at = _doubleTapAt;
    final width = MediaQuery.sizeOf(context).width;
    if (at == null || _bloc.state.isLive || (at.dx > width / 3 && at.dx < width * 2 / 3)) {
      _bloc.add(const PlayerTogglePlay());
    } else {
      _bloc.add(PlayerSeekBy(Duration(seconds: at.dx < width / 3 ? -10 : 10)));
    }
    _showControls();
  }

  /// Ao vivo: deslizar para cima/baixo troca de canal.
  void _onVerticalSwipe(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    if (!_bloc.state.isLive || v.abs() < 300) return;
    _bloc.add(PlayerItemStepped(v < 0 ? 1 : -1));
    _showControls();
  }

  void _showControls() {
    if (!_controlsVisible) setState(() => _controlsVisible = true);
    _scheduleHide();
  }

  Future<void> _toggleFullScreen() async {
    if (!isDesktop) return;
    _fullScreen = !_fullScreen;
    await windowManager.setFullScreen(_fullScreen);
    setState(() {});
  }

  Future<void> _pickAudio() async {
    _hideTimer?.cancel();
    final tracks = _bloc.state.tracks;
    final id = await showTrackPicker(
      context,
      title: 'Áudio',
      tracks: tracks.audio,
      selectedId: tracks.selectedAudio,
    );
    if (id != null && id.isNotEmpty) _bloc.add(PlayerAudioSelected(id));
    _scheduleHide();
  }

  Future<void> _pickSubtitle() async {
    _hideTimer?.cancel();
    final tracks = _bloc.state.tracks;
    final id = await showTrackPicker(
      context,
      title: 'Legendas',
      tracks: tracks.subtitles,
      selectedId: tracks.selectedSubtitle,
      allowNone: true,
    );
    // '' = "Desligar".
    if (id != null) _bloc.add(PlayerSubtitleSelected(id.isEmpty ? null : id));
    _scheduleHide();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final live = _bloc.state.isLive;
    _showControls();

    if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.mediaPlayPause) {
      _bloc.add(const PlayerTogglePlay());
    } else if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.mediaRewind) {
      _bloc.add(PlayerSeekBy(Duration(seconds: shift ? -30 : -10)));
    } else if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.mediaFastForward) {
      _bloc.add(PlayerSeekBy(Duration(seconds: shift ? 30 : 10)));
    } else if (live &&
        (key == LogicalKeyboardKey.arrowUp ||
            key == LogicalKeyboardKey.pageUp ||
            key == LogicalKeyboardKey.channelUp)) {
      _bloc.add(const PlayerItemStepped(1));
    } else if (live &&
        (key == LogicalKeyboardKey.arrowDown ||
            key == LogicalKeyboardKey.pageDown ||
            key == LogicalKeyboardKey.channelDown)) {
      _bloc.add(const PlayerItemStepped(-1));
    } else if (key == LogicalKeyboardKey.keyN || key == LogicalKeyboardKey.mediaTrackNext) {
      _bloc.add(const PlayerItemStepped(1));
    } else if (key == LogicalKeyboardKey.keyP || key == LogicalKeyboardKey.mediaTrackPrevious) {
      _bloc.add(const PlayerItemStepped(-1));
    } else if (key == LogicalKeyboardKey.keyA) {
      _pickAudio();
    } else if (key == LogicalKeyboardKey.keyL) {
      _pickSubtitle();
    } else if (key == LogicalKeyboardKey.keyF || key == LogicalKeyboardKey.f11) {
      _toggleFullScreen();
    } else if (key == LogicalKeyboardKey.escape && _fullScreen) {
      _toggleFullScreen();
    } else if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.goBack ||
        key == LogicalKeyboardKey.backspace) {
      Navigator.of(context).maybePop();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: _onKey,
        child: MouseRegion(
          onHover: (_) => _showControls(),
          cursor: _controlsVisible ? SystemMouseCursors.basic : SystemMouseCursors.none,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _toggleControls,
            onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
            onDoubleTap: _onDoubleTap,
            onVerticalDragEnd: _onVerticalSwipe,
            child: Stack(
              fit: StackFit.expand,
              children: [
                VideoSurface(engine: _engine),
                BlocBuilder<PlayerBloc, PlayerState>(
                  bloc: _bloc,
                  builder: (context, state) => Stack(
                    fit: StackFit.expand,
                    children: [
                      if (state.buffering && state.error == null)
                        const Center(child: CircularProgressIndicator()),
                      if (state.error != null) _ErrorOverlay(message: state.error!),
                      AnimatedOpacity(
                        opacity: _controlsVisible || !state.playing ? 1 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: IgnorePointer(
                          ignoring: !(_controlsVisible || !state.playing),
                          child: PlayerControls(
                            state: state,
                            fullScreen: _fullScreen,
                            onBack: () => Navigator.of(context).maybePop(),
                            onTogglePlay: () => _bloc.add(const PlayerTogglePlay()),
                            onSeekBy: (d) => _bloc.add(PlayerSeekBy(d)),
                            onSeekTo: (d) => _bloc.add(PlayerSeekTo(d)),
                            onStep: (d) => _bloc.add(PlayerItemStepped(d)),
                            onAudio: _pickAudio,
                            onSubtitle: _pickSubtitle,
                            onFullScreen: isDesktop ? _toggleFullScreen : null,
                            extraActions: [
                              if (_engine case final HybridEngine hybrid)
                                ValueListenableBuilder<EngineKind?>(
                                  valueListenable: hybrid.active,
                                  builder: (_, kind, _) => kind == EngineKind.av
                                      ? Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            IconButton(
                                              tooltip: 'Janelinha (PiP)',
                                              icon: const Icon(Icons.picture_in_picture_alt),
                                              onPressed: hybrid.togglePip,
                                            ),
                                            const AirPlayButton(),
                                          ],
                                        )
                                      : const SizedBox.shrink(),
                                ),
                            ],
                          ),
                        ),
                      ),
                      if (state.nextCountdown != null)
                        Positioned(
                          right: 32,
                          bottom: 140,
                          child: NextEpisodeCard(
                            seconds: state.nextCountdown!,
                            title: state.hasNext
                                ? state.request!.items[state.index + 1].title
                                : '',
                            onPlayNow: () => _bloc.add(const PlayerItemStepped(1)),
                            onCancel: () => _bloc.add(const PlayerNextCancelled()),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorOverlay extends StatelessWidget {
  const _ErrorOverlay({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        constraints: const BoxConstraints(maxWidth: 520),
        decoration: BoxDecoration(
          color: AppColors.background.withValues(alpha: 0.9),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40, color: AppColors.warning),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
