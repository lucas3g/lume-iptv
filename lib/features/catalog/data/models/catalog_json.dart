import '../../domain/entities/category.dart';
import '../../domain/entities/channel.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/vod_detail.dart';
import '../../domain/entities/vod_item.dart';
import '../datasources/m3u_parser.dart';

/// Serialização das listas do catálogo para o cache em disco.
abstract final class CatalogJson {
  static Map<String, dynamic> category(Category c) => {'id': c.id, 'name': c.name};

  static Category categoryFrom(Map<String, dynamic> j) =>
      Category(id: j['id'] as String, name: j['name'] as String);

  static Map<String, dynamic> channel(Channel c) => {
        'id': c.id,
        'num': c.num,
        'name': c.name,
        'cat': c.categoryId,
        'logo': c.logo,
        'epg': c.epgId,
        'arc': c.hasArchive,
        'url': c.directUrl,
      };

  static Channel channelFrom(Map<String, dynamic> j) => Channel(
        id: j['id'] as String,
        num: j['num'] as int,
        name: j['name'] as String,
        categoryId: j['cat'] as String,
        logo: j['logo'] as String?,
        epgId: j['epg'] as String?,
        hasArchive: j['arc'] as bool? ?? false,
        directUrl: j['url'] as String?,
      );

  static Map<String, dynamic> vod(VodItem v) => {
        'id': v.id,
        'name': v.name,
        'type': v.type.name,
        'cat': v.categoryId,
        'poster': v.poster,
        'year': v.year,
        'rating': v.rating,
        'added': v.added,
        'ext': v.containerExtension,
        'url': v.directUrl,
      };

  static VodItem vodFrom(Map<String, dynamic> j) => VodItem(
        id: j['id'] as String,
        name: j['name'] as String,
        type: ContentType.values.byName(j['type'] as String),
        categoryId: j['cat'] as String,
        poster: j['poster'] as String?,
        year: j['year'] as String?,
        rating: (j['rating'] as num?)?.toDouble(),
        added: j['added'] as int?,
        containerExtension: j['ext'] as String?,
        directUrl: j['url'] as String?,
      );

  static Map<String, dynamic> episode(Episode e) => {
        'id': e.id,
        's': e.season,
        'n': e.number,
        'title': e.title,
        'ext': e.containerExtension,
        'img': e.image,
        'url': e.directUrl,
      };

  static Episode episodeFrom(Map<String, dynamic> j) => Episode(
        id: j['id'] as String,
        season: j['s'] as int,
        number: j['n'] as int,
        title: j['title'] as String,
        containerExtension: j['ext'] as String?,
        image: j['img'] as String?,
        directUrl: j['url'] as String?,
      );

  static List<Map<String, dynamic>> list<T>(List<T> items, Map<String, dynamic> Function(T) f) =>
      items.map(f).toList();

  static List<T> listFrom<T>(dynamic raw, T Function(Map<String, dynamic>) f) =>
      (raw as List).cast<Map<String, dynamic>>().map(f).toList();

  static Map<String, dynamic> m3u(M3uCatalog c) => {
        'liveCats': list(c.liveCategories, category),
        'channels': list(c.channels, channel),
        'movieCats': list(c.movieCategories, category),
        'movies': list(c.movies, vod),
        'seriesCats': list(c.seriesCategories, category),
        'series': list(c.series, vod),
        'episodes': {
          for (final e in c.seriesEpisodes.entries)
            e.key: [for (final s in e.value) for (final ep in s.episodes) episode(ep)],
        },
      };

  static M3uCatalog m3uFrom(Map<String, dynamic> j) {
    final episodes = <String, List<Season>>{};
    (j['episodes'] as Map<String, dynamic>).forEach((seriesId, raw) {
      final bySeason = <int, List<Episode>>{};
      for (final ep in listFrom(raw, episodeFrom)) {
        bySeason.putIfAbsent(ep.season, () => []).add(ep);
      }
      episodes[seriesId] = [
        for (final s in bySeason.entries) Season(number: s.key, episodes: s.value),
      ]..sort((a, b) => a.number.compareTo(b.number));
    });
    return M3uCatalog(
      liveCategories: listFrom(j['liveCats'], categoryFrom),
      channels: listFrom(j['channels'], channelFrom),
      movieCategories: listFrom(j['movieCats'], categoryFrom),
      movies: listFrom(j['movies'], vodFrom),
      seriesCategories: listFrom(j['seriesCats'], categoryFrom),
      series: listFrom(j['series'], vodFrom),
      seriesEpisodes: episodes,
    );
  }
}
