import 'package:equatable/equatable.dart';

import '../../catalog/domain/entities/vod_item.dart';

/// Destaque do TMDB ("em alta na semana").
class Highlight extends Equatable {
  const Highlight({
    required this.tmdbId,
    required this.isSeries,
    required this.title,
    this.originalTitle = '',
    this.year = '',
    this.overview = '',
    this.backdrop = '',
    this.poster = '',
  });

  final int tmdbId;
  final bool isSeries;
  final String title;
  final String originalTitle;
  final String year;
  final String overview;

  /// Caminhos do TMDB (`/abc.jpg`).
  final String backdrop;
  final String poster;

  String get backdropUrl => 'https://image.tmdb.org/t/p/w780$backdrop';

  /// Para o destaque largo do desktop.
  String get backdropLargeUrl => 'https://image.tmdb.org/t/p/w1280$backdrop';

  @override
  List<Object?> get props => [tmdbId, isSeries];
}

/// Destaque que existe na playlist: tocar abre o item dela.
class MatchedHighlight extends Equatable {
  const MatchedHighlight(this.highlight, this.item);

  final Highlight highlight;
  final VodItem item;

  @override
  List<Object?> get props => [highlight, item];
}
