import '../../domain/entities/category.dart';
import '../../domain/entities/channel.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/vod_detail.dart';
import '../../domain/entities/vod_item.dart';

/// Resultado do parse de uma M3U, já separado em live/filmes/séries.
class M3uCatalog {
  const M3uCatalog({
    required this.liveCategories,
    required this.channels,
    required this.movieCategories,
    required this.movies,
    required this.seriesCategories,
    required this.series,
    required this.seriesEpisodes,
  });

  final List<Category> liveCategories;
  final List<Channel> channels;
  final List<Category> movieCategories;
  final List<VodItem> movies;
  final List<Category> seriesCategories;
  final List<VodItem> series;

  /// id da série → temporadas.
  final Map<String, List<Season>> seriesEpisodes;
}

/// Parser M3U/M3U8 estendido (#EXTINF com tvg-*, group-title).
/// Função de topo para poder rodar em isolate via `compute`.
M3uCatalog parseM3u(String content) {
  final attrRe = RegExp(r'([\w-]+)="([^"]*)"');
  final episodeRe = RegExp(r'^(.*?)[\s._-]*[Ss](\d{1,2})[\s._-]*[Ee](\d{1,3})');
  final vodExt = RegExp(r'\.(mp4|mkv|avi|mov|wmv|flv|m4v)(\?|$)', caseSensitive: false);

  final liveCats = <String, Category>{};
  final movieCats = <String, Category>{};
  final seriesCats = <String, Category>{};
  final channels = <Channel>[];
  final movies = <VodItem>[];
  final seriesItems = <String, VodItem>{};
  final episodes = <String, Map<int, List<Episode>>>{};

  Map<String, String>? attrs;
  String? title;

  for (final rawLine in content.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.startsWith('#EXTINF')) {
      attrs = {for (final m in attrRe.allMatches(line)) m.group(1)!.toLowerCase(): m.group(2)!};
      final comma = line.lastIndexOf(',');
      title = comma >= 0 ? line.substring(comma + 1).trim() : null;
      continue;
    }
    if (line.startsWith('#')) continue;
    if (attrs == null) continue;

    final url = line;
    final name = (title?.isNotEmpty ?? false) ? title! : (attrs['tvg-name'] ?? 'Sem nome');
    final group = (attrs['group-title']?.trim().isNotEmpty ?? false)
        ? attrs['group-title']!.trim()
        : 'Outros';
    final logo = attrs['tvg-logo'];
    final lowerUrl = url.toLowerCase();

    final isSeries = lowerUrl.contains('/series/') ||
        (vodExt.hasMatch(url) && episodeRe.hasMatch(name));
    final isMovie = !isSeries && (lowerUrl.contains('/movie/') || vodExt.hasMatch(url));

    if (isSeries) {
      seriesCats.putIfAbsent(group, () => Category(id: group, name: group));
      final m = episodeRe.firstMatch(name);
      final showName = (m?.group(1)?.trim().isNotEmpty ?? false) ? m!.group(1)!.trim() : name;
      final season = int.tryParse(m?.group(2) ?? '') ?? 1;
      final number = int.tryParse(m?.group(3) ?? '') ?? 1;
      final seriesId = 'sr_${showName.toLowerCase()}';
      seriesItems.putIfAbsent(
        seriesId,
        () => VodItem(
          id: seriesId,
          name: showName,
          type: ContentType.series,
          categoryId: group,
          poster: logo,
        ),
      );
      final seasonMap = episodes.putIfAbsent(seriesId, () => {});
      seasonMap.putIfAbsent(season, () => []).add(Episode(
            id: '${seriesId}_${season}_$number',
            season: season,
            number: number,
            title: name,
            image: logo,
            directUrl: url,
          ));
    } else if (isMovie) {
      movieCats.putIfAbsent(group, () => Category(id: group, name: group));
      movies.add(VodItem(
        id: 'mv_${movies.length + 1}',
        name: name,
        type: ContentType.movie,
        categoryId: group,
        poster: logo,
        directUrl: url,
      ));
    } else {
      liveCats.putIfAbsent(group, () => Category(id: group, name: group));
      final num = channels.length + 1;
      channels.add(Channel(
        id: 'ch_$num',
        num: num,
        name: name,
        categoryId: group,
        logo: logo,
        epgId: attrs['tvg-id'],
        directUrl: url,
      ));
    }
    attrs = null;
    title = null;
  }

  return M3uCatalog(
    liveCategories: liveCats.values.toList(),
    channels: channels,
    movieCategories: movieCats.values.toList(),
    movies: movies,
    seriesCategories: seriesCats.values.toList(),
    series: seriesItems.values.toList(),
    seriesEpisodes: {
      for (final e in episodes.entries)
        e.key: (e.value.entries
                .map((s) => Season(
                      number: s.key,
                      episodes: s.value..sort((a, b) => a.number.compareTo(b.number)),
                    ))
                .toList()
              ..sort((a, b) => a.number.compareTo(b.number))),
    },
  );
}
