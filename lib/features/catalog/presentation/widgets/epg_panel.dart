import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/motion.dart';
import '../../domain/entities/epg_program.dart';

String _hm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _day(DateTime d) {
  const days = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
  return '${days[d.weekday - 1]}, ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
}

double _elapsed(EpgProgram p, DateTime now) {
  final total = p.length.inSeconds;
  return total <= 0 ? 0 : (now.difference(p.start).inSeconds / total).clamp(0, 1);
}

/// Guia do canal agrupado por dia. Programas passados com arquivo podem ser
/// assistidos (catch-up) quando [onCatchup] é informado.
class EpgPanel extends StatelessWidget {
  const EpgPanel({
    super.key,
    required this.programs,
    required this.loading,
    this.onCatchup,
  });

  final List<EpgProgram> programs;
  final bool loading;
  final ValueChanged<EpgProgram>? onCatchup;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.5)));
    }
    if (programs.isEmpty) {
      return const Center(
        child: Text('Sem guia de programação', style: TextStyle(color: AppColors.textMuted)),
      );
    }
    final now = DateTime.now();
    final rows = <Widget>[];
    DateTime? lastDay;
    for (final p in programs) {
      final day = DateTime(p.start.year, p.start.month, p.start.day);
      if (day != lastDay) {
        lastDay = day;
        rows.add(Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 6),
          child: Text(_day(day).toUpperCase(), style: AppTheme.overline),
        ));
      }
      final live = p.isLive(now);
      final past = p.isPast(now);
      final canReplay = onCatchup != null && p.hasArchive && past;
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: FocusableTile(
          onTap: canReplay ? () => onCatchup!(p) : null,
          color: live ? AppColors.surfaceHigh : Colors.transparent,
          foreground: past ? AppColors.textSecondary : AppColors.text,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              SizedBox(
                width: 52,
                child: Text(_hm(p.start), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 14, fontWeight: live ? FontWeight.w600 : FontWeight.w500),
                    ),
                    if (live) ...[
                      const SizedBox(height: 6),
                      GrowBar(value: _elapsed(p, now), color: AppColors.live, height: 3),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (live)
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LiveDot(size: 7),
                    SizedBox(width: 6),
                    Text('Agora', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.live)),
                  ],
                ),
              if (canReplay)
                const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.replay, size: 16, color: AppColors.accent),
                    SizedBox(width: 4),
                    Text('Rever', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.accent)),
                  ],
                ),
            ],
          ),
        ),
      ));
    }
    return ListView(padding: EdgeInsets.zero, children: rows);
  }
}

/// Programa atual + barra de andamento, exibido sob o mini-player.
class NowPlayingInfo extends StatelessWidget {
  const NowPlayingInfo({super.key, required this.programs});

  final List<EpgProgram> programs;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final current = programs.where((p) => p.isLive(now)).firstOrNull;
    if (current == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(current.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textSoft)),
        const SizedBox(height: 8),
        GrowBar(value: _elapsed(current, now), color: AppColors.live, height: 3),
        if (current.description?.isNotEmpty ?? false) ...[
          const SizedBox(height: 8),
          Text(
            current.description!,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.textSecondary, height: 1.45),
          ),
        ],
      ],
    );
  }
}
