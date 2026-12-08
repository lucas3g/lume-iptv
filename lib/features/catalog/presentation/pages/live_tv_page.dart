import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/pin_dialog.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../player/domain/services/media_engine.dart';
import '../../../player/domain/entities/playback.dart';
import '../../../player/presentation/bloc/player_bloc.dart';
import '../../../player/presentation/pages/player_page.dart';
import '../../../player/presentation/widgets/video_surface.dart';
import '../../domain/entities/channel.dart';
import '../../domain/entities/epg_program.dart';
import '../bloc/live/live_tv_bloc.dart';
import '../widgets/category_chips.dart';
import '../widgets/category_column.dart';
import '../widgets/channel_logo.dart';
import '../widgets/epg_panel.dart';

/// TV ao vivo: categorias | canais | mini-player + EPG.
/// Clique/Enter num canal toca no mini-player; de novo abre em tela cheia.
/// Tecla F no canal focado alterna favorito.
class LiveTvPage extends StatefulWidget {
  const LiveTvPage({super.key, required this.account, this.embedded = false, this.active = true});

  final PlaylistAccount account;

  /// Dentro da barra lateral do desktop: sem AppBar nem fundo próprios.
  final bool embedded;

  /// Fora da tela (outra seção da barra lateral), a prévia para de tocar.
  final bool active;

  @override
  State<LiveTvPage> createState() => _LiveTvPageState();
}

class _LiveTvPageState extends State<LiveTvPage> {
  final LiveTvBloc _bloc = getIt<LiveTvBloc>();
  final MediaEngine _previewEngine = getIt<MediaEngine>();
  late final PlayerBloc _previewBloc = getIt<PlayerBloc>(param1: _previewEngine);

  Channel? _previewing;

  @override
  void initState() {
    super.initState();
    _bloc.add(LiveTvStarted(widget.account));
  }

  @override
  void didUpdateWidget(LiveTvPage old) {
    super.didUpdateWidget(old);
    if (widget.active == old.active) return;
    if (!widget.active) {
      _previewBloc.add(const PlayerStopped());
    } else if (_previewing case final channel?) {
      _startPreview(channel);
    }
  }

  @override
  void dispose() {
    _bloc.close();
    _previewBloc.close().whenComplete(_previewEngine.dispose);
    super.dispose();
  }

  Future<void> _onCategory(CategoryEntry entry) async {
    if (_bloc.isCategoryLocked(entry.id)) {
      final ok = await showPinDialog(context, validate: _bloc.validatePin);
      if (ok) _bloc.add(LiveCategoryUnlocked(entry.id));
      return;
    }
    _bloc.add(LiveCategorySelected(entry.id));
  }

  void _startPreview(Channel channel) {
    final request = _bloc.playbackFor(channel);
    if (request == null) return;
    setState(() => _previewing = channel);
    _previewBloc.add(PlayerStarted(request));
  }

  Future<void> _openFullScreen(PlaybackRequest request) async {
    _previewBloc.add(const PlayerStopped());
    await PlayerPage.open(context, request);
    if (!mounted) return;
    final last = _previewing;
    if (last != null) _startPreview(last);
  }

  void _onChannelTap(Channel channel) {
    if (_previewing?.id == channel.id) {
      final request = _bloc.playbackFor(channel);
      if (request != null) _openFullScreen(request);
    } else {
      _startPreview(channel);
    }
  }

  void _onCatchup(EpgProgram program) {
    final channel = _bloc.state.focusedChannel;
    if (channel == null) return;
    final request = _bloc.catchupFor(channel, program);
    if (request != null) _openFullScreen(request);
  }

  void _toggleFocusedFavorite() {
    final channel = _bloc.state.focusedChannel;
    if (channel != null) _bloc.add(LiveFavoriteToggled(channel));
  }

  List<CategoryEntry> _entries(LiveTvState s) => [
        CategoryEntry(
          id: LiveTvBloc.allId,
          name: 'Todos',
          count: s.countFor(LiveTvBloc.allId),
          icon: Icons.apps,
        ),
        CategoryEntry(
          id: LiveTvBloc.favoritesId,
          name: 'Favoritos',
          count: s.countFor(LiveTvBloc.favoritesId),
          icon: Icons.star,
        ),
        for (final c in s.categories)
          CategoryEntry(
            id: c.id,
            name: c.name,
            count: s.countFor(c.id),
            locked: _bloc.isCategoryLocked(c.id),
          ),
      ];

  Widget _ready(LiveTvState state) {
    final list = Column(
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SearchField(
            hint: 'Buscar canal',
            onChanged: (q) => _bloc.add(LiveSearchChanged(q)),
          ),
        ),
        Expanded(
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.keyF): _toggleFocusedFavorite,
            },
            child: _ChannelList(
              channels: state.visible,
              favorites: state.favorites,
              previewingId: _previewing?.id,
              onFocused: (c) => _bloc.add(LiveChannelFocused(c)),
              onTap: _onChannelTap,
              onFavorite: (c) => _bloc.add(LiveFavoriteToggled(c)),
            ),
          ),
        ),
      ],
    );
    final preview = _PreviewPanel(
      engine: _previewEngine,
      playerBloc: _previewBloc,
      channel: _previewing,
      focused: state.focusedChannel,
      epg: state.epg,
      epgLoading: state.epgLoading,
      onFullScreen: _previewing == null ? null : () => _onChannelTap(_previewing!),
      onCatchup: widget.account.isXtream ? _onCatchup : null,
    );
    return LayoutBuilder(
      builder: (context, box) {
        // Com espaço: categorias | canais | prévia. Estreito: categorias em pílulas.
        if (box.maxWidth >= 1000) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CategoryColumn(
                entries: _entries(state),
                selectedId: state.selectedCategoryId,
                onSelected: _onCategory,
                width: 220,
              ),
              const SizedBox(width: 18),
              SizedBox(width: 360, child: list),
              const SizedBox(width: 18),
              Expanded(child: preview),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CategoryChips(
              entries: _entries(state),
              selectedId: state.selectedCategoryId,
              onSelected: _onCategory,
              padding: EdgeInsets.zero,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(width: 320, child: list),
                  const SizedBox(width: 16),
                  Expanded(child: preview),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = BlocBuilder<LiveTvBloc, LiveTvState>(
      bloc: _bloc,
      builder: (context, state) => switch (state.status) {
        LiveTvStatus.loading => const LoadingView(message: 'Carregando canais...'),
        LiveTvStatus.error => ErrorView(
            message: state.error ?? 'Erro ao carregar canais',
            onRetry: () => _bloc.add(LiveTvStarted(widget.account)),
          ),
        LiveTvStatus.ready => Padding(
            padding: widget.embedded ? const EdgeInsets.fromLTRB(28, 4, 28, 24) : const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: _ready(state),
          ),
      },
    );
    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(title: Text('Ao vivo · ${widget.account.name}')),
      body: DecoratedBox(decoration: AppTheme.backgroundGradient, child: content),
    );
  }
}

class _ChannelList extends StatelessWidget {
  const _ChannelList({
    required this.channels,
    required this.favorites,
    required this.previewingId,
    required this.onFocused,
    required this.onTap,
    required this.onFavorite,
  });

  final List<Channel> channels;
  final Set<String> favorites;
  final String? previewingId;
  final ValueChanged<Channel> onFocused;
  final ValueChanged<Channel> onTap;
  final ValueChanged<Channel> onFavorite;

  @override
  Widget build(BuildContext context) {
    if (channels.isEmpty) return const EmptyView(message: 'Nenhum canal');
    return DecoratedBox(
      decoration: BoxDecoration(color: const Color(0xFF17141B), borderRadius: BorderRadius.circular(20)),
      child: FocusTraversalGroup(
        child: ListView.builder(
          padding: const EdgeInsets.all(8),
          itemCount: channels.length,
          itemExtent: 70,
          itemBuilder: (context, i) {
            final c = channels[i];
            final playing = c.id == previewingId;
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: FocusableTile(
                autofocus: i == 0,
                selected: playing,
                color: playing ? AppColors.surfaceHigh : Colors.transparent,
                borderRadius: 14,
                onTap: () => onTap(c),
                onLongPress: () => onFavorite(c),
                onFocusChange: (f) {
                  if (f) onFocused(c);
                },
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        width: 46,
                        height: 46,
                        color: AppColors.surface,
                        padding: const EdgeInsets.all(5),
                        child: ChannelLogo(channel: c),
                      ),
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 34,
                      child: Text('${c.num}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    ),
                    Expanded(
                      child: Text(
                        c.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (c.hasArchive)
                      const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(Icons.history, size: 16, color: AppColors.textSecondary),
                      ),
                    if (favorites.contains(c.id))
                      const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: Icon(Icons.star, size: 17, color: AppColors.favorite),
                      ),
                    if (playing) const Padding(padding: EdgeInsets.only(left: 10, right: 4), child: Equalizer()),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({
    required this.engine,
    required this.playerBloc,
    required this.channel,
    required this.focused,
    required this.epg,
    required this.epgLoading,
    required this.onFullScreen,
    required this.onCatchup,
  });

  final MediaEngine engine;
  final PlayerBloc playerBloc;
  final Channel? channel;
  final Channel? focused;
  final List<EpgProgram> epg;
  final bool epgLoading;
  final VoidCallback? onFullScreen;
  final ValueChanged<EpgProgram>? onCatchup;

  @override
  Widget build(BuildContext context) {
    final playing = channel;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 60, offset: Offset(0, 30))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: GestureDetector(
                onDoubleTap: onFullScreen,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Colors.black),
                    VideoSurface(engine: engine),
                    if (playing == null)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                            'Escolha um canal para ver aqui.\nClique de novo (ou Enter) para tela cheia.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary, height: 1.5),
                          ),
                        ),
                      )
                    else ...[
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Color(0x73000000), Color(0x00000000), Color(0x00000000), Color(0xB3000000)],
                            stops: [0, 0.3, 0.6, 1],
                          ),
                        ),
                      ),
                      Positioned(
                        top: 14,
                        left: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0x8C121016),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              LiveDot(size: 7),
                              SizedBox(width: 8),
                              Text('AO VIVO', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 18,
                        right: 18,
                        bottom: 16,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 400),
                                child: Text(
                                  playing.name,
                                  key: ValueKey(playing.id),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.title(24),
                                ),
                              ),
                            ),
                            if (onFullScreen != null)
                              Pressable(
                                onTap: onFullScreen,
                                hoverScale: 1.04,
                                child: Container(
                                  height: 38,
                                  padding: const EdgeInsets.symmetric(horizontal: 14),
                                  decoration: BoxDecoration(
                                    color: AppColors.text,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.fullscreen_rounded, size: 18, color: AppColors.background),
                                      SizedBox(width: 6),
                                      Text('Tela cheia', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.background)),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    BlocBuilder<PlayerBloc, PlayerState>(
                      bloc: playerBloc,
                      builder: (context, s) {
                        if (playing == null) return const SizedBox.shrink();
                        if (s.error != null) {
                          return const Center(
                            child: Icon(Icons.error_outline, size: 40, color: AppColors.live),
                          );
                        }
                        return s.buffering
                            ? const Center(child: SizedBox.square(dimension: 28, child: CircularProgressIndicator(strokeWidth: 2.5)))
                            : const SizedBox.shrink();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Container(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 8),
            decoration: BoxDecoration(color: const Color(0xFF17141B), borderRadius: BorderRadius.circular(20)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (focused != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('GUIA · ${focused!.name.toUpperCase()}', style: AppTheme.overline, maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 8),
                        NowPlayingInfo(programs: epg),
                      ],
                    ),
                  ),
                Expanded(
                  child: EpgPanel(programs: epg, loading: epgLoading, onCatchup: onCatchup),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
