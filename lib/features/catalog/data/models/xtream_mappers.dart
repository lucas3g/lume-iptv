import 'dart:convert';

import '../../domain/entities/category.dart';
import '../../domain/entities/channel.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/epg_program.dart';
import '../../domain/entities/vod_detail.dart';
import '../../domain/entities/vod_item.dart';

/// Conversões das respostas do player_api.php para entidades de domínio,
/// seguindo a normalização do app original.
abstract final class XtreamMappers {
  static String? _str(dynamic v) {
    if (v == null) return null;
    final s = '$v'.trim();
    return s.isEmpty || s == 'null' ? null : s;
  }

  static int? _int(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}');

  static double? _double(dynamic v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

  static Category category(Map<String, dynamic> j) => Category(
        id: '${j['category_id']}',
        name: _str(j['category_name']) ?? 'Sem nome',
      );

  static Channel channel(Map<String, dynamic> j, int fallbackNum) => Channel(
        id: '${j['stream_id']}',
        num: _int(j['num']) ?? fallbackNum,
        name: _str(j['name']) ?? 'Canal',
        categoryId: _str(j['category_id']) ?? 'other',
        logo: _str(j['stream_icon']),
        epgId: _str(j['epg_channel_id']),
        hasArchive: '${j['tv_archive']}' == '1',
      );

  static String? _year(Map<String, dynamic> j) {
    final raw = _str(j['year']) ??
        _str(j['releaseDate']) ??
        _str(j['releasedate']) ??
        _str(j['release_date']);
    return raw?.split('-').first;
  }

  static double? _rating(Map<String, dynamic> j) {
    final r = _double(j['rating']);
    if (r != null && r > 0) return r;
    final r5 = _double(j['rating_5based']);
    return r5 == null || r5 == 0 ? null : r5 * 2;
  }

  static VodItem vod(Map<String, dynamic> j, ContentType type) => VodItem(
        id: '${j['stream_id'] ?? j['series_id']}',
        name: _str(j['name']) ?? 'Sem título',
        type: type,
        categoryId: _str(j['category_id']) ?? 'other',
        poster: _str(j['stream_icon']) ?? _str(j['cover']),
        year: _year(j),
        rating: _rating(j),
        added: _int(j['added']) ?? _int(j['last_modified']),
        containerExtension: _str(j['container_extension']),
      );

  static String? _backdrop(dynamic v) {
    if (v is List && v.isNotEmpty) return _str(v.first);
    return _str(v);
  }

  static MovieDetail movieDetail(VodItem item, Map<String, dynamic> j) {
    final info = (j['info'] is Map ? j['info'] : <String, dynamic>{}) as Map<String, dynamic>;
    final data = (j['movie_data'] is Map ? j['movie_data'] : <String, dynamic>{})
        as Map<String, dynamic>;
    final secs = _int(info['duration_secs']);
    return MovieDetail(
      item: item,
      description: _str(info['description']) ?? _str(info['plot']) ?? _str(info['overview']),
      genre: _str(info['genre']),
      cast: _str(info['cast']) ?? _str(info['actors']),
      director: _str(info['director']),
      duration: secs == null ? null : Duration(seconds: secs),
      backdrop: _backdrop(info['backdrop_path']) ?? _str(info['cover_big']),
      trailerYoutubeId: _str(info['youtube_trailer']),
      containerExtension: _str(data['container_extension']) ?? item.containerExtension,
    );
  }

  static SeriesDetail seriesDetail(VodItem item, Map<String, dynamic> j) {
    final info = (j['info'] is Map ? j['info'] : <String, dynamic>{}) as Map<String, dynamic>;
    final rawEpisodes = j['episodes'];
    final bySeason = <int, List<Episode>>{};

    void addEpisode(String seasonKey, Map<String, dynamic> e) {
      final epInfo = (e['info'] is Map ? e['info'] : <String, dynamic>{}) as Map<String, dynamic>;
      final season = _int(e['season']) ?? _int(seasonKey) ?? 1;
      final secs = _int(epInfo['duration_secs']);
      bySeason.putIfAbsent(season, () => []).add(Episode(
            id: '${e['id']}',
            season: season,
            number: _int(e['episode_num']) ?? (bySeason[season]!.length + 1),
            title: _str(e['title']) ?? 'Episódio',
            containerExtension: _str(e['container_extension']),
            plot: _str(epInfo['plot']),
            image: _str(epInfo['movie_image']) ?? _str(epInfo['cover_big']),
            duration: secs == null ? null : Duration(seconds: secs),
            directUrl: _str(e['direct_source']),
          ));
    }

    // O servidor pode devolver um mapa {"1": [...]} ou uma lista de listas.
    if (rawEpisodes is Map) {
      rawEpisodes.forEach((k, v) {
        if (v is List) {
          for (final e in v.whereType<Map<String, dynamic>>()) {
            addEpisode('$k', e);
          }
        }
      });
    } else if (rawEpisodes is List) {
      for (final (i, list) in rawEpisodes.indexed) {
        if (list is List) {
          for (final e in list.whereType<Map<String, dynamic>>()) {
            addEpisode('${i + 1}', e);
          }
        }
      }
    }

    final seasons = bySeason.entries
        .map((e) => Season(
              number: e.key,
              episodes: e.value..sort((a, b) => a.number.compareTo(b.number)),
            ))
        .toList()
      ..sort((a, b) => a.number.compareTo(b.number));

    return SeriesDetail(
      item: item,
      seasons: seasons,
      description: _str(info['plot']) ?? _str(info['description']) ?? _str(info['overview']),
      genre: _str(info['genre']),
      cast: _str(info['cast']),
      backdrop: _backdrop(info['backdrop_path']) ?? _str(info['cover']),
      trailerYoutubeId: _str(info['youtube_trailer']),
    );
  }

  static String _b64(dynamic v) {
    final s = _str(v);
    if (s == null) return '';
    try {
      return utf8.decode(base64.decode(s), allowMalformed: true);
    } catch (_) {
      return s;
    }
  }

  /// `get_simple_data_table`: título e descrição chegam em base64.
  static EpgProgram? epg(Map<String, dynamic> j) {
    final start = _int(j['start_timestamp']);
    final stop = _int(j['stop_timestamp']);
    if (start == null || stop == null) return null;
    return EpgProgram(
      title: _b64(j['title']),
      description: _b64(j['description']),
      start: DateTime.fromMillisecondsSinceEpoch(start * 1000),
      end: DateTime.fromMillisecondsSinceEpoch(stop * 1000),
      hasArchive: '${j['has_archive']}' == '1',
    );
  }
}
