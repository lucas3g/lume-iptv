import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/pin_dialog.dart';
import '../../../../core/widgets/routes.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/vod_item.dart';
import '../bloc/vod/vod_bloc.dart';
import '../widgets/category_chips.dart';
import '../widgets/category_column.dart';
import '../widgets/poster_card.dart';
import 'detail_page.dart';

/// Filmes ou séries no celular: busca, categorias em faixa e grade de 3
/// colunas. Toque abre os detalhes; segurar favorita.
class MobileVodPage extends StatefulWidget {
  const MobileVodPage({super.key, required this.account, required this.type});

  final PlaylistAccount account;
  final ContentType type;

  @override
  State<MobileVodPage> createState() => _MobileVodPageState();
}

class _MobileVodPageState extends State<MobileVodPage> {
  final VodBloc _bloc = getIt<VodBloc>();

  bool get _isMovies => widget.type == ContentType.movie;

  @override
  void initState() {
    super.initState();
    _bloc.add(VodStarted(widget.account, widget.type));
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  Future<void> _onCategory(CategoryEntry entry) async {
    if (_bloc.isCategoryLocked(entry.id)) {
      final ok = await showPinDialog(context, validate: _bloc.validatePin);
      if (ok) _bloc.add(VodCategoryUnlocked(entry.id));
      return;
    }
    _bloc.add(VodCategorySelected(entry.id));
  }

  Future<void> _open(VodItem item) async {
    await Navigator.of(context).push(detailRoute<void>(DetailPage(account: widget.account, item: item)));
    _bloc.add(const VodLibraryRefreshed());
  }

  List<CategoryEntry> _entries(VodState s) => [
        if (s.continueWatching.isNotEmpty)
          const CategoryEntry(id: VodBloc.continueId, name: 'Continuar', count: 0, icon: Icons.history),
        const CategoryEntry(id: VodBloc.allId, name: 'Todos', count: 0, icon: Icons.apps),
        const CategoryEntry(id: VodBloc.favoritesId, name: 'Favoritos', count: 0, icon: Icons.star),
        for (final c in s.categories)
          CategoryEntry(id: c.id, name: c.name, count: 0, locked: _bloc.isCategoryLocked(c.id)),
      ];

  String _sortLabel(VodSort sort) => switch (sort) {
        VodSort.none => 'Recentes',
        VodSort.az => 'A-Z',
        VodSort.za => 'Z-A',
      };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<VodBloc, VodState>(
      bloc: _bloc,
      builder: (context, state) {
        switch (state.status) {
          case VodStatus.loading:
            return LoadingView(message: _isMovies ? 'Carregando filmes...' : 'Carregando séries...');
          case VodStatus.error:
            return ErrorView(
              message: state.error ?? 'Erro ao carregar',
              onRetry: () => _bloc.add(VodStarted(widget.account, widget.type)),
            );
          case VodStatus.ready:
            break;
        }
        return Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: MobileSearchField(
                    hint: _isMovies ? 'Buscar filme' : 'Buscar série',
                    onChanged: (q) => _bloc.add(VodSearchChanged(q)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12, bottom: 6),
                  child: TextButton.icon(
                    onPressed: () => _bloc.add(const VodSortToggled()),
                    icon: const Icon(Icons.sort, size: 18),
                    label: Text(_sortLabel(state.sort)),
                  ),
                ),
              ],
            ),
            CategoryChips(
              entries: _entries(state),
              selectedId: state.selectedCategoryId,
              onSelected: _onCategory,
            ),
            Expanded(
              child: state.visible.isEmpty
                  ? const EmptyView(message: 'Nada por aqui')
                  : GridView.builder(
                      padding: EdgeInsets.fromLTRB(12, 12, 12, MediaQuery.paddingOf(context).bottom + 16),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        childAspectRatio: 0.5,
                        crossAxisSpacing: 6,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: state.visible.length,
                      itemBuilder: (_, i) {
                        final item = state.visible[i];
                        return FadeRise(
                          key: ValueKey(item.id),
                          // Cascata só na primeira tela; ao rolar, só a linha.
                          index: i < 12 ? i : i % 3,
                          child: PosterCard(
                          item: item,
                          isFavorite: state.favorites.contains(item.id),
                          progress: _bloc.progressOf(item),
                          onTap: () => _open(item),
                          onLongPress: () => _bloc.add(VodFavoriteToggled(item)),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
