part of 'vod_bloc.dart';

enum VodStatus { loading, ready, error }

class VodState extends Equatable {
  const VodState({
    this.status = VodStatus.loading,
    this.type = ContentType.movie,
    this.error,
    this.categories = const [],
    this.items = const [],
    this.visible = const [],
    this.selectedCategoryId = VodBloc.allId,
    this.favorites = const {},
    this.continueWatching = const [],
    this.lockedCategoryIds = const {},
    this.unlockedCategoryIds = const {},
    this.query = '',
    this.sort = VodSort.none,
  });

  final VodStatus status;
  final ContentType type;
  final String? error;
  final List<Category> categories;
  final List<VodItem> items;
  final List<VodItem> visible;
  final String selectedCategoryId;
  final Set<String> favorites;
  final List<WatchProgress> continueWatching;
  final Set<String> lockedCategoryIds;
  final Set<String> unlockedCategoryIds;
  final String query;
  final VodSort sort;

  int countFor(String categoryId) => switch (categoryId) {
        VodBloc.allId => items.length,
        VodBloc.favoritesId => favorites.length,
        VodBloc.continueId => continueWatching.length,
        final id => items.where((i) => i.categoryId == id).length,
      };

  VodState copyWith({
    VodStatus? status,
    List<Category>? categories,
    List<VodItem>? items,
    List<VodItem>? visible,
    String? selectedCategoryId,
    Set<String>? favorites,
    List<WatchProgress>? continueWatching,
    Set<String>? lockedCategoryIds,
    Set<String>? unlockedCategoryIds,
    String? query,
    VodSort? sort,
  }) =>
      VodState(
        status: status ?? this.status,
        type: type,
        error: error,
        categories: categories ?? this.categories,
        items: items ?? this.items,
        visible: visible ?? this.visible,
        selectedCategoryId: selectedCategoryId ?? this.selectedCategoryId,
        favorites: favorites ?? this.favorites,
        continueWatching: continueWatching ?? this.continueWatching,
        lockedCategoryIds: lockedCategoryIds ?? this.lockedCategoryIds,
        unlockedCategoryIds: unlockedCategoryIds ?? this.unlockedCategoryIds,
        query: query ?? this.query,
        sort: sort ?? this.sort,
      );

  @override
  List<Object?> get props => [
        status,
        type,
        error,
        categories,
        items,
        visible,
        selectedCategoryId,
        favorites,
        continueWatching,
        lockedCategoryIds,
        unlockedCategoryIds,
        query,
        sort,
      ];
}
