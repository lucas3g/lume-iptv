import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/motion.dart';
import '../../domain/entities/playback.dart';
import '../bloc/player_bloc.dart';

String formatDuration(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// Camada de controles sobre o vídeo (stateless: tudo vem do [PlayerState]).
class PlayerControls extends StatelessWidget {
  const PlayerControls({
    super.key,
    required this.state,
    required this.fullScreen,
    required this.onBack,
    required this.onTogglePlay,
    required this.onSeekBy,
    required this.onSeekTo,
    required this.onStep,
    required this.onAudio,
    required this.onSubtitle,
    required this.onFullScreen,
    this.extraActions = const [],
  });

  final PlayerState state;
  final bool fullScreen;
  final VoidCallback onBack;
  final VoidCallback onTogglePlay;
  final ValueChanged<Duration> onSeekBy;
  final ValueChanged<Duration> onSeekTo;
  final ValueChanged<int> onStep;
  final VoidCallback onAudio;
  final VoidCallback onSubtitle;
  final VoidCallback? onFullScreen;

  /// Botões extras à direita (AirPlay e PiP no iPhone).
  final List<Widget> extraActions;

  @override
  Widget build(BuildContext context) {
    final item = state.current;
    return SafeArea(
      child: Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 24, 40),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x99000000), Color(0x00000000)],
            ),
          ),
          child: Row(
            children: [
              _Btn(icon: Icons.arrow_back_rounded, tooltip: 'Voltar (Esc)', onTap: onBack),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item?.title ?? '',
                      style: AppTheme.title(22),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item?.subtitle != null)
                      Text(
                        item!.subtitle!,
                        style: const TextStyle(color: AppColors.textSoft),
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (state.isLive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0x2EEF7A65),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LiveDot(size: 7),
                      SizedBox(width: 8),
                      Text('AO VIVO',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: Color(0xFFF6A595))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.fromLTRB(24, 48, 24, 20),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Color(0xBF000000), Color(0x00000000)],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!state.isLive && state.duration > Duration.zero)
                _ProgressBar(
                  position: state.position,
                  duration: state.duration,
                  onSeek: onSeekTo,
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _Btn(
                    icon: Icons.skip_previous,
                    tooltip: state.isLive ? 'Canal anterior' : 'Anterior (P)',
                    onTap: state.hasPrevious ? () => onStep(-1) : null,
                  ),
                  if (!state.isLive)
                    _Btn(
                      icon: Icons.replay_10,
                      tooltip: 'Voltar 10 s (←)',
                      onTap: () => onSeekBy(const Duration(seconds: -10)),
                    ),
                  _Btn(
                    icon: state.playing ? Icons.pause : Icons.play_arrow,
                    tooltip: 'Play/Pause (Espaço)',
                    onTap: onTogglePlay,
                    big: true,
                  ),
                  if (!state.isLive)
                    _Btn(
                      icon: Icons.forward_10,
                      tooltip: 'Avançar 10 s (→)',
                      onTap: () => onSeekBy(const Duration(seconds: 10)),
                    ),
                  _Btn(
                    icon: Icons.skip_next,
                    tooltip: state.isLive ? 'Próximo canal' : 'Próximo (N)',
                    onTap: state.hasNext ? () => onStep(1) : null,
                  ),
                  const Spacer(),
                  _Btn(
                    icon: Icons.audiotrack,
                    tooltip: 'Áudio (A)',
                    onTap: state.tracks.audio.length > 1 ? onAudio : null,
                  ),
                  _Btn(
                    icon: Icons.subtitles,
                    tooltip: 'Legendas (L)',
                    onTap: state.tracks.subtitles.isNotEmpty ? onSubtitle : null,
                  ),
                  ...extraActions,
                  if (onFullScreen != null)
                    _Btn(
                      icon: fullScreen ? Icons.fullscreen_exit : Icons.fullscreen,
                      tooltip: 'Tela cheia (F)',
                      onTap: onFullScreen,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  const _Btn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.big = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Tooltip(
        message: tooltip,
        child: Opacity(
          opacity: onTap == null ? 0.35 : 1,
          child: FocusableTile(
            onTap: onTap,
            focusScale: 1.08,
            padding: EdgeInsets.all(big ? 14 : 10),
            color: big ? AppColors.text : const Color(0x2EF5EFE6),
            foreground: big ? AppColors.background : AppColors.text,
            borderRadius: 40,
            child: Icon(icon, size: big ? 34 : 24),
          ),
        ),
      ),
    );
  }
}

class _ProgressBar extends StatefulWidget {
  const _ProgressBar({required this.position, required this.duration, required this.onSeek});

  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onSeek;

  @override
  State<_ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<_ProgressBar> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final total = widget.duration.inMilliseconds.toDouble();
    final value = (_dragValue ?? widget.position.inMilliseconds.toDouble()).clamp(0.0, total);
    return Row(
      children: [
        Text(formatDuration(Duration(milliseconds: value.round())),
            style: const TextStyle(fontSize: 13, color: AppColors.textSoft, fontFeatures: [FontFeature.tabularFigures()])),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              activeTrackColor: AppColors.accent,
              thumbColor: Colors.white,
            ),
            child: Slider(
              value: value,
              max: total,
              onChanged: (v) => setState(() => _dragValue = v),
              onChangeEnd: (v) {
                widget.onSeek(Duration(milliseconds: v.round()));
                setState(() => _dragValue = null);
              },
            ),
          ),
        ),
        Text(formatDuration(widget.duration),
            style: const TextStyle(fontSize: 13, color: AppColors.textSoft, fontFeatures: [FontFeature.tabularFigures()])),
      ],
    );
  }
}

class NextEpisodeCard extends StatelessWidget {
  const NextEpisodeCard({
    super.key,
    required this.seconds,
    required this.title,
    required this.onPlayNow,
    required this.onCancel,
  });

  final int seconds;
  final String title;
  final VoidCallback onPlayNow;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 360,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 18))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Próximo episódio em $seconds s',
              style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTheme.title(17)),
          const SizedBox(height: 14),
          Row(
            children: [
              FocusableTile(
                onTap: onPlayNow,
                color: AppColors.accent,
                foreground: AppColors.onAccent,
                child: const Text('Assistir agora', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 8),
              FocusableTile(onTap: onCancel, color: AppColors.surfaceHigh, child: const Text('Cancelar')),
            ],
          ),
        ],
      ),
    );
  }
}

/// Lista de faixas. Retorna o id escolhido, '' para "Desligar" ou null.
Future<String?> showTrackPicker(
  BuildContext context, {
  required String title,
  required List<MediaTrackInfo> tracks,
  required String? selectedId,
  bool allowNone = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 360,
        child: ListView(
          shrinkWrap: true,
          children: [
            if (allowNone)
              _TrackTile(
                label: 'Desligar',
                selected: selectedId == null,
                autofocus: selectedId == null,
                onTap: () => Navigator.of(ctx).pop(''),
              ),
            for (final t in tracks)
              _TrackTile(
                label: t.label,
                selected: t.id == selectedId,
                autofocus: t.id == selectedId,
                onTap: () => Navigator.of(ctx).pop(t.id),
              ),
          ],
        ),
      ),
    ),
  );
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({
    required this.label,
    required this.selected,
    required this.onTap,
    this.autofocus = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: FocusableTile(
        autofocus: autofocus,
        selected: selected,
        onTap: onTap,
        child: Row(
          children: [
            Expanded(child: Text(label)),
            if (selected) const Icon(Icons.check, size: 18),
          ],
        ),
      ),
    );
  }
}
