import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../bloc/home_bloc.dart';

/// Rodapé com dados da playlist ativa (equivalente ao `footer-info` original).
class AccountFooter extends StatelessWidget {
  const AccountFooter({super.key, required this.state});

  final HomeState state;

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final account = state.account;
    final info = state.info;
    const label = TextStyle(color: AppColors.textSecondary);

    if (account == null) {
      return const Text(
        'Nenhuma playlist cadastrada — abra "Playlists" para adicionar.',
        style: label,
      );
    }

    return Wrap(
      spacing: 32,
      runSpacing: 8,
      children: [
        Text.rich(TextSpan(children: [
          const TextSpan(text: 'Playlist: ', style: label),
          TextSpan(text: account.name),
        ])),
        Text.rich(TextSpan(children: [
          const TextSpan(text: 'Tipo: ', style: label),
          TextSpan(text: account.isXtream ? 'Xtream Codes' : 'M3U'),
        ])),
        if (info != null && account.isXtream) ...[
          Text.rich(TextSpan(children: [
            const TextSpan(text: 'Status: ', style: label),
            TextSpan(
              text: info.isTrial ? '${info.status} (teste)' : info.status,
              style: TextStyle(color: info.isActive ? AppColors.accent : AppColors.warning),
            ),
          ])),
          if (info.expiresAt != null)
            Text.rich(TextSpan(children: [
              const TextSpan(text: 'Expira em: ', style: label),
              TextSpan(text: _date(info.expiresAt!)),
            ])),
          if (info.maxConnections != null)
            Text.rich(TextSpan(children: [
              const TextSpan(text: 'Conexões: ', style: label),
              TextSpan(text: '${info.activeConnections ?? 0}/${info.maxConnections}'),
            ])),
        ],
        if (state.infoError != null)
          Text(state.infoError!, style: const TextStyle(color: AppColors.warning)),
      ],
    );
  }
}
