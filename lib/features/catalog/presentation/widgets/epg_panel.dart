import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../domain/entities/epg_program.dart';

String _hm(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String _day(DateTime d) {
  const days = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
  return '${days[d.weekday - 1]}, ${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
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
    if (loading) return const Center(child: CircularProgressIndicator());
    if (programs.isEmpty) {
      return const Center(
        child: Text('Sem guia de programação', style: TextStyle(color: Colors.white54)),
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
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
          child: Text(_day(day), style: const TextStyle(color: AppColors.accent)),
        ));
      }
      final live = p.isLive(now);
      final canReplay = onCatchup != null && p.hasArchive && p.isPast(now);
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: FocusableTile(
          selected: live,
          onTap: canReplay ? () => onCatchup!(p) : null,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                child: Text('${_hm(p.start)} - ${_hm(p.end)}', style: const TextStyle(fontSize: 12)),
              ),
              Expanded(
                child: Text(
                  p.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: live ? FontWeight.bold : FontWeight.normal),
                ),
              ),
              if (live) const Icon(Icons.circle, size: 10, color: Colors.redAccent),
              if (canReplay) const Icon(Icons.replay, size: 18),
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
    final total = current.length.inSeconds;
    final elapsed = now.difference(current.start).inSeconds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(current.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: total <= 0 ? 0 : (elapsed / total).clamp(0, 1),
          color: AppColors.accent,
          backgroundColor: Colors.white12,
        ),
        if (current.description?.isNotEmpty ?? false) ...[
          const SizedBox(height: 6),
          Text(
            current.description!,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }
}
