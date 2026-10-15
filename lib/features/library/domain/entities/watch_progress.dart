import 'package:equatable/equatable.dart';

import '../../../catalog/domain/entities/content_type.dart';

/// Progresso de reprodução de um filme ou episódio.
/// [key]: `movie:{id}` ou `series:{seriesId}:{season}:{episode}`.
class WatchProgress extends Equatable {
  const WatchProgress({
    required this.key,
    required this.type,
    required this.itemId,
    required this.title,
    required this.position,
    required this.duration,
    required this.updatedAt,
    this.poster,
    this.season,
    this.episode,
  });

  final String key;
  final ContentType type;

  /// id do filme ou da série.
  final String itemId;
  final String title;
  final String? poster;
  final Duration position;
  final Duration duration;
  final DateTime updatedAt;
  final int? season;
  final int? episode;

  static String movieKey(String id) => 'movie:$id';
  static String episodeKey(String seriesId, int season, int episode) =>
      'series:$seriesId:$season:$episode';

  double get percent => duration.inMilliseconds <= 0
      ? 0
      : (position.inMilliseconds / duration.inMilliseconds).clamp(0, 1);

  /// Mesmo limiar do original: acima de 99% conta como assistido.
  bool get isFinished => percent >= 0.99;
  bool get isResumable => position.inSeconds > 30 && !isFinished;

  WatchProgress copyWith({Duration? position, Duration? duration}) => WatchProgress(
        key: key,
        type: type,
        itemId: itemId,
        title: title,
        poster: poster,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        updatedAt: DateTime.now(),
        season: season,
        episode: episode,
      );

  @override
  List<Object?> get props => [key, position, duration];
}
