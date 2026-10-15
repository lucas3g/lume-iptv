import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/utils/result.dart';
import '../../../../account/domain/entities/playlist_account.dart';
import '../../../../library/domain/entities/app_settings.dart';
import '../../../../library/domain/entities/watch_progress.dart';
import '../../../../library/domain/usecases/library_usecases.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/content_type.dart';
import '../../../domain/entities/vod_item.dart';
import '../../../domain/usecases/catalog_usecases.dart';

part 'vod_event.dart';
part 'vod_state.dart';

enum VodSort { none, az, za }

/// Lista de filmes ou séries (mesmo bloc, parametrizado por [ContentType]).
class VodBloc extends Bloc<VodEvent, VodState> {
  VodBloc(
    this._getCategories,
    this._getItems,
    this._getFavorites,
    this._toggleFavorite,
    this._getContinue,
    this._getCategoryPrefs,
    this._isLocked,
    this._getSettings,
  ) : super(const VodState()) {
    on<VodStarted>(_onStarted);
    on<VodCategorySelected>(_onCategorySelected);
    on<VodCategoryUnlocked>(_onCategoryUnlocked);
    on<VodSearchChanged>(_onSearch);
    on<VodSortToggled>(_onSort);
    on<VodFavoriteToggled>(_onFavorite);
    on<VodLibraryRefreshed>(_onLibraryRefreshed);
  }

  final GetCategories _getCategories;
  final GetVodItems _getItems;
  final GetFavorites _getFavorites;
  final ToggleFavorite _toggleFavorite;
  final GetContinueWatching _getContinue;
  final GetCategoryPrefs _getCategoryPrefs;
  final IsCategoryLocked _isLocked;
  final GetSettings _getSettings;

  PlaylistAccount? _account;
  ContentType _type = ContentType.movie;

  static const continueId = '__continue__';
  static const favoritesId = '__fav__';
  static const allId = '__all__';

  Future<void> _onStarted(VodStarted e, Emitter<VodState> emit) async {
    _account = e.account;
    _type = e.type;
    emit(VodState(status: VodStatus.loading, type: e.type));

    final cats = await _getCategories(CatalogParams(e.account, e.type));
    final items = await _getItems(CatalogParams(e.account, e.type));
    if (items case Error(:final failure)) {
      emit(VodState(status: VodStatus.error, type: e.type, error: failure.message));
      return;
    }
    final all = (items as Success<List<VodItem>>).value;
    final categories = switch (cats) {
      Success(:final value) => value,
      Error() => <Category>[],
    };

    final prefs = _getCategoryPrefs(e.account.id);
    final hidden = {
      for (final c in categories)
        if (prefs.hidden.contains(CategoryPrefs.keyOf(e.type, c.id))) c.id,
    };
    final visibleCats = categories.where((c) => !hidden.contains(c.id)).toList();

    final next = VodState(
      status: VodStatus.ready,
      type: e.type,
      categories: visibleCats,
      items: all.where((i) => !hidden.contains(i.categoryId)).toList(),
      lockedCategoryIds: {
        for (final c in visibleCats)
          if (_isLocked(prefs, e.type, c)) c.id,
      },
      favorites: _getFavorites(e.account.id, e.type),
      continueWatching: _getContinue(e.account.id, e.type),
      selectedCategoryId: allId,
    );
    emit(next.copyWith(visible: _filter(next)));
  }

  List<VodItem> _filter(VodState s) {
    bool allowed(VodItem i) =>
        !s.lockedCategoryIds.contains(i.categoryId) || s.unlockedCategoryIds.contains(i.categoryId);

    List<VodItem> list;
    switch (s.selectedCategoryId) {
      case continueId:
        final byId = {for (final i in s.items) i.id: i};
        list = [
          for (final p in s.continueWatching)
            if (byId[p.itemId] case final VodItem item when allowed(item)) item,
        ];
      case favoritesId:
        list = s.items.where((i) => s.favorites.contains(i.id)).where(allowed).toList();
      case allId:
        list = s.items.where(allowed).toList();
      default:
        list = s.items.where((i) => i.categoryId == s.selectedCategoryId).toList();
    }

    final q = s.query.trim().toLowerCase();
    if (q.isNotEmpty) list = list.where((i) => i.name.toLowerCase().contains(q)).toList();

    switch (s.sort) {
      case VodSort.az:
        list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case VodSort.za:
        list.sort((a, b) => b.name.toLowerCase().compareTo(a.name.toLowerCase()));
      case VodSort.none:
        break;
    }
    return list;
  }

  void _emitFiltered(VodState next, Emitter<VodState> emit) =>
      emit(next.copyWith(visible: _filter(next)));

  void _onCategorySelected(VodCategorySelected e, Emitter<VodState> emit) =>
      _emitFiltered(state.copyWith(selectedCategoryId: e.id), emit);

  void _onCategoryUnlocked(VodCategoryUnlocked e, Emitter<VodState> emit) => _emitFiltered(
        state.copyWith(
          unlockedCategoryIds: {...state.unlockedCategoryIds, e.id},
          selectedCategoryId: e.id,
        ),
        emit,
      );

  void _onSearch(VodSearchChanged e, Emitter<VodState> emit) =>
      _emitFiltered(state.copyWith(query: e.query), emit);

  void _onSort(VodSortToggled e, Emitter<VodState> emit) {
    final next = VodSort.values[(state.sort.index + 1) % VodSort.values.length];
    _emitFiltered(state.copyWith(sort: next), emit);
  }

  Future<void> _onFavorite(VodFavoriteToggled e, Emitter<VodState> emit) async {
    final account = _account;
    if (account == null) return;
    await _toggleFavorite(account.id, _type, e.item.id);
    _emitFiltered(state.copyWith(favorites: _getFavorites(account.id, _type)), emit);
  }

  void _onLibraryRefreshed(VodLibraryRefreshed e, Emitter<VodState> emit) {
    final account = _account;
    if (account == null || state.status != VodStatus.ready) return;
    _emitFiltered(
      state.copyWith(
        favorites: _getFavorites(account.id, _type),
        continueWatching: _getContinue(account.id, _type),
      ),
      emit,
    );
  }

  // --- Consultas usadas pela tela ---

  bool isCategoryLocked(String id) =>
      state.lockedCategoryIds.contains(id) && !state.unlockedCategoryIds.contains(id);

  bool validatePin(String pin) => _getSettings().pinCode == pin;

  /// Percentual assistido para a barra de progresso do pôster.
  double? progressOf(VodItem item) =>
      state.continueWatching.where((p) => p.itemId == item.id).firstOrNull?.percent;
}
