part of 'live_tv_bloc.dart';

enum LiveTvStatus { loading, ready, error }

class LiveTvState extends Equatable {
  const LiveTvState({
    this.status = LiveTvStatus.loading,
    this.error,
    this.categories = const [],
    this.channels = const [],
    this.visible = const [],
    this.selectedCategoryId = LiveTvBloc.allId,
    this.favorites = const {},
    this.lockedCategoryIds = const {},
    this.unlockedCategoryIds = const {},
    this.query = '',
    this.focusedChannel,
    this.epg = const [],
    this.epgLoading = false,
  });

  final LiveTvStatus status;
  final String? error;
  final List<Category> categories;
  final List<Channel> channels;
  final List<Channel> visible;
  final String selectedCategoryId;
  final Set<String> favorites;
  final Set<String> lockedCategoryIds;
  final Set<String> unlockedCategoryIds;
  final String query;
  final Channel? focusedChannel;
  final List<EpgProgram> epg;
  final bool epgLoading;

  int countFor(String categoryId) => switch (categoryId) {
        LiveTvBloc.allId => channels.length,
        LiveTvBloc.favoritesId => favorites.length,
        final id => channels.where((c) => c.categoryId == id).length,
      };

  LiveTvState copyWith({
    LiveTvStatus? status,
    List<Category>? categories,
    List<Channel>? channels,
    List<Channel>? visible,
    String? selectedCategoryId,
    Set<String>? favorites,
    Set<String>? lockedCategoryIds,
    Set<String>? unlockedCategoryIds,
    String? query,
    Channel? Function()? focusedChannel,
    List<EpgProgram>? epg,
    bool? epgLoading,
  }) =>
      LiveTvState(
        status: status ?? this.status,
        error: error,
        categories: categories ?? this.categories,
        channels: channels ?? this.channels,
        visible: visible ?? this.visible,
        selectedCategoryId: selectedCategoryId ?? this.selectedCategoryId,
        favorites: favorites ?? this.favorites,
        lockedCategoryIds: lockedCategoryIds ?? this.lockedCategoryIds,
        unlockedCategoryIds: unlockedCategoryIds ?? this.unlockedCategoryIds,
        query: query ?? this.query,
        focusedChannel: focusedChannel != null ? focusedChannel() : this.focusedChannel,
        epg: epg ?? this.epg,
        epgLoading: epgLoading ?? this.epgLoading,
      );

  @override
  List<Object?> get props => [
        status,
        error,
        categories,
        channels,
        visible,
        selectedCategoryId,
        favorites,
        lockedCategoryIds,
        unlockedCategoryIds,
        query,
        focusedChannel,
        epg,
        epgLoading,
      ];
}
