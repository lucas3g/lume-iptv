import 'package:equatable/equatable.dart';

import 'vod_item.dart';

class MovieDetail extends Equatable {
  const MovieDetail({
    required this.item,
    this.description,
    this.genre,
    this.cast,
    this.director,
    this.duration,
    this.backdrop,
    this.trailerYoutubeId,
    this.containerExtension,
  });

  final VodItem item;
  final String? description;
  final String? genre;
  final String? cast;
  final String? director;
  final Duration? duration;
  final String? backdrop;
  final String? trailerYoutubeId;
  final String? containerExtension;

  @override
  List<Object?> get props => [item];
}

class Episode extends Equatable {
  const Episode({
    required this.id,
    required this.season,
    required this.number,
    required this.title,
    this.containerExtension,
    this.plot,
    this.image,
    this.duration,
    this.directUrl,
  });

  final String id;
  final int season;
  final int number;
  final String title;
  final String? containerExtension;
  final String? plot;
  final String? image;
  final Duration? duration;
  final String? directUrl;

  String get label => 'T$season E$number';

  @override
  List<Object?> get props => [id, season, number];
}

class Season extends Equatable {
  const Season({required this.number, required this.episodes, this.name});

  final int number;
  final String? name;
  final List<Episode> episodes;

  @override
  List<Object?> get props => [number, episodes];
}

class SeriesDetail extends Equatable {
  const SeriesDetail({
    required this.item,
    required this.seasons,
    this.description,
    this.genre,
    this.cast,
    this.backdrop,
    this.trailerYoutubeId,
  });

  final VodItem item;
  final List<Season> seasons;
  final String? description;
  final String? genre;
  final String? cast;
  final String? backdrop;
  final String? trailerYoutubeId;

  /// Episódios em ordem, usados para "próximo episódio".
  List<Episode> get allEpisodes => [for (final s in seasons) ...s.episodes];

  @override
  List<Object?> get props => [item, seasons];
}
