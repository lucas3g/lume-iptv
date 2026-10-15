part of 'detail_bloc.dart';

enum DetailStatus { loading, ready, error }

class DetailState extends Equatable {
  const DetailState({
    this.status = DetailStatus.loading,
    this.error,
    this.item,
    this.movie,
    this.series,
    this.selectedSeason,
    this.isFavorite = false,
    this.movieProgress,
    this.episodeProgress = const {},
  });

  final DetailStatus status;
  final String? error;
  final VodItem? item;
  final MovieDetail? movie;
  final SeriesDetail? series;
  final int? selectedSeason;
  final bool isFavorite;
  final WatchProgress? movieProgress;

  /// id do episódio → progresso salvo.
  final Map<String, WatchProgress> episodeProgress;

  List<Episode> get seasonEpisodes =>
      series?.seasons.where((s) => s.number == selectedSeason).firstOrNull?.episodes ?? const [];

  /// Episódio para "continuar": o último assistido; se já terminado, o seguinte.
  Episode? get resumeEpisode {
    final s = series;
    if (s == null || episodeProgress.isEmpty) return null;
    final episodes = s.allEpisodes;
    WatchProgress? latest;
    var latestIndex = -1;
    for (final (i, ep) in episodes.indexed) {
      final p = episodeProgress[ep.id];
      if (p != null && (latest == null || p.updatedAt.isAfter(latest.updatedAt))) {
        latest = p;
        latestIndex = i;
      }
    }
    if (latest == null) return null;
    if (latest.isFinished) {
      return latestIndex + 1 < episodes.length ? episodes[latestIndex + 1] : null;
    }
    return episodes[latestIndex];
  }

  DetailState copyWith({
    DetailStatus? status,
    String? error,
    MovieDetail? movie,
    SeriesDetail? series,
    int? selectedSeason,
    bool? isFavorite,
    WatchProgress? Function()? movieProgress,
    Map<String, WatchProgress>? episodeProgress,
  }) =>
      DetailState(
        status: status ?? this.status,
        error: error ?? this.error,
        item: item,
        movie: movie ?? this.movie,
        series: series ?? this.series,
        selectedSeason: selectedSeason ?? this.selectedSeason,
        isFavorite: isFavorite ?? this.isFavorite,
        movieProgress: movieProgress != null ? movieProgress() : this.movieProgress,
        episodeProgress: episodeProgress ?? this.episodeProgress,
      );

  @override
  List<Object?> get props => [
        status,
        error,
        item,
        movie,
        series,
        selectedSeason,
        isFavorite,
        movieProgress,
        episodeProgress,
      ];
}
