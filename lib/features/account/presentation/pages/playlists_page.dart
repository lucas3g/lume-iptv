import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/state_views.dart';
import '../../domain/entities/playlist_account.dart';
import '../bloc/playlists_bloc.dart';
import '../widgets/add_playlist_dialog.dart';
import '../widgets/funplay_sync_dialog.dart';

class PlaylistsPage extends StatefulWidget {
  const PlaylistsPage({super.key});

  @override
  State<PlaylistsPage> createState() => _PlaylistsPageState();
}

class _PlaylistsPageState extends State<PlaylistsPage> {
  final PlaylistsBloc _bloc = getIt<PlaylistsBloc>();

  @override
  void initState() {
    super.initState();
    _bloc.add(const PlaylistsStarted());
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  Future<void> _add() => showDialog<void>(
    context: context,
    builder: (_) => AddPlaylistDialog(bloc: _bloc),
  );

  Future<void> _syncFunPlay() => showDialog<void>(
    context: context,
    builder: (_) => FunPlaySyncDialog(bloc: _bloc),
  );

  Future<void> _confirmRemove(PlaylistAccount account) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir playlist?'),
        content: Text(
          '"${account.name}" e seus favoritos/progresso deixarão de aparecer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok ?? false) _bloc.add(PlaylistRemoveRequested(account.id));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Playlists')),
      body: DecoratedBox(
        decoration: AppTheme.backgroundGradient,
        child: BlocConsumer<PlaylistsBloc, PlaylistsState>(
          bloc: _bloc,
          listenWhen: (a, b) => b.message != null && a.message != b.message,
          listener: (context, state) => ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(content: Text(state.message!))),
          builder: (context, state) {
            if (state.status == PlaylistsStatus.loading)
              return const LoadingView();
            return ListView(
              padding: EdgeInsets.symmetric(
                horizontal: MediaQuery.sizeOf(context).width < 600 ? 16 : 48,
                vertical: 24,
              ),
              children: [
                FocusableTile(
                  autofocus: true,
                  onTap: _add,
                  color: AppColors.surface,
                  padding: const EdgeInsets.all(18),
                  child: const Row(
                    children: [
                      Icon(Icons.add),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Adicionar playlist',
                          style: TextStyle(fontSize: 18),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                FocusableTile(
                  onTap: _syncFunPlay,
                  color: AppColors.surface,
                  padding: const EdgeInsets.all(18),
                  child: const Row(
                    children: [
                      Icon(Icons.cloud_download_outlined),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Sincronizar Fun Play',
                          style: TextStyle(fontSize: 18),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (state.accounts.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: EmptyView(
                      message: 'Adicione uma conta Xtream Codes ou uma URL de lista M3U.',
                    ),
                  ),
                for (final (i, a) in state.accounts.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: FocusableTile(
                            selected: a.id == state.selectedId,
                            onTap: () =>
                                _bloc.add(PlaylistSelectRequested(a.id)),
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 40,
                                  child: Text(
                                    '${i + 1}',
                                    style: const TextStyle(fontSize: 18),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        a.name,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        '${a.isXtream ? 'Xtream' : 'M3U'} • ${a.url}',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                if (a.id == state.selectedId)
                                  const Padding(
                                    padding: EdgeInsets.only(left: 12),
                                    child: Icon(Icons.check_circle),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Tooltip(
                          message: 'Excluir',
                          child: FocusableTile(
                            onTap: () => _confirmRemove(a),
                            padding: const EdgeInsets.all(16),
                            child: const Icon(Icons.delete_outline),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
