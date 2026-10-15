import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/focusable_tile.dart';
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
  final VoidCallback onFullScreen;

  @override
  Widget build(BuildContext context) {
    final item = state.current;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 24, 32),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black87, Colors.transparent],
            ),
          ),
          child: Row(
            children: [
              IconButton(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Voltar (Esc)',
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item?.title ?? '',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item?.subtitle != null)
                      Text(
                        item!.subtitle!,
                        style: const TextStyle(color: AppColors.textSecondary),
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              if (state.isLive)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.danger,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text('AO VIVO', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
            ],
          ),
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 20),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Colors.black87, Colors.transparent],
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
      padding: const EdgeInsets.only(right: 8),
      child: Tooltip(
        message: tooltip,
        child: Opacity(
          opacity: onTap == null ? 0.35 : 1,
          child: FocusableTile(
            onTap: onTap,
            padding: EdgeInsets.all(big ? 12 : 8),
            color: Colors.black38,
            borderRadius: 40,
            child: Icon(icon, size: big ? 36 : 26),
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
        Text(formatDuration(Duration(milliseconds: value.round()))),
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
        Text(formatDuration(widget.duration)),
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Próximo episódio em $seconds s',
              style: const TextStyle(color: AppColors.accent)),
          const SizedBox(height: 4),
          Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 12),
          Row(
            children: [
              FocusableTile(onTap: onPlayNow, child: const Text('Assistir agora')),
              const SizedBox(width: 8),
              FocusableTile(onTap: onCancel, child: const Text('Cancelar')),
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
