import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/pin_dialog.dart';
import '../../../../core/widgets/routes.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/vod_item.dart';
import '../bloc/vod/vod_bloc.dart';
import '../widgets/category_column.dart';
import '../widgets/poster_card.dart';
import 'detail_page.dart';

/// Filmes ou séries: categorias | grade de pôsteres. Tecla F favorita o item focado.
class VodPage extends StatefulWidget {
  const VodPage({super.key, required this.account, required this.type, this.embedded = false});

  final PlaylistAccount account;
  final ContentType type;

  /// Dentro da barra lateral do desktop: sem AppBar nem fundo próprios.
  final bool embedded;

  @override
  State<VodPage> createState() => _VodPageState();
}

class _VodPageState extends State<VodPage> {
  final VodBloc _bloc = getIt<VodBloc>();
  VodItem? _focused;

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
    CategoryEntry(
      id: VodBloc.continueId,
      name: 'Continuar assistindo',
      count: s.countFor(VodBloc.continueId),
      icon: Icons.history,
    ),
    CategoryEntry(id: VodBloc.favoritesId, name: 'Favoritos', count: s.countFor(VodBloc.favoritesId), icon: Icons.star),
    CategoryEntry(id: VodBloc.allId, name: 'Todos', count: s.countFor(VodBloc.allId), icon: Icons.apps),
    for (final c in s.categories)
      CategoryEntry(id: c.id, name: c.name, count: s.countFor(c.id), locked: _bloc.isCategoryLocked(c.id)),
  ];

  String _sortLabel(VodSort sort) => switch (sort) {
    VodSort.none => 'Recentes',
    VodSort.az => 'A-Z',
    VodSort.za => 'Z-A',
  };

  @override
  Widget build(BuildContext context) {
    final content = BlocBuilder<VodBloc, VodState>(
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
        return Padding(
          padding: widget.embedded ? const EdgeInsets.fromLTRB(28, 4, 20, 0) : const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CategoryColumn(
                entries: _entries(state),
                selectedId: state.selectedCategoryId,
                onSelected: _onCategory,
                width: 230,
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 8, bottom: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: SearchField(
                              hint: _isMovies ? 'Buscar filme' : 'Buscar série',
                              onChanged: (q) => _bloc.add(VodSearchChanged(q)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          FocusableTile(
                            onTap: () => _bloc.add(const VodSortToggled()),
                            child: Row(
                              children: [
                                const Icon(Icons.sort, size: 18),
                                const SizedBox(width: 6),
                                Text(_sortLabel(state.sort)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: state.visible.isEmpty
                          ? const EmptyView(message: 'Nada por aqui')
                          : CallbackShortcuts(
                              bindings: {
                                const SingleActivator(LogicalKeyboardKey.keyF): () {
                                  final item = _focused;
                                  if (item != null) _bloc.add(VodFavoriteToggled(item));
                                },
                              },
                              child: FocusTraversalGroup(
                                child: GridView.builder(
                                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 24),
                                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                    maxCrossAxisExtent: 190,
                                    childAspectRatio: 0.54,
                                    crossAxisSpacing: 14,
                                    mainAxisSpacing: 18,
                                  ),
                                  itemCount: state.visible.length,
                                  itemBuilder: (context, i) {
                                    final item = state.visible[i];
                                    return FadeRise(
                                      key: ValueKey(item.id),
                                      // Cascata só na primeira tela; ao rolar, só a linha.
                                      index: i < 18 ? i : i % 6,
                                      child: PosterCard(
                                        item: item,
                                        autofocus: i == 0,
                                        isFavorite: state.favorites.contains(item.id),
                                        progress: _bloc.progressOf(item),
                                        onFocused: () => _focused = item,
                                        onTap: () => _open(item),
                                        onLongPress: () => _bloc.add(VodFavoriteToggled(item)),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(title: Text(_isMovies ? 'Filmes' : 'Séries')),
      body: DecoratedBox(decoration: AppTheme.backgroundGradient, child: content),
    );
  }
}
