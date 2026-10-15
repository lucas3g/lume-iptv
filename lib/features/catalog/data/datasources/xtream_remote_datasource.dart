import '../../../../core/error/exceptions.dart';
import '../../../../core/network/http_client.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/channel.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/epg_program.dart';
import '../../domain/entities/vod_detail.dart';
import '../../domain/entities/vod_item.dart';
import '../models/xtream_mappers.dart';

abstract interface class XtreamRemoteDataSource {
  Future<List<Category>> getCategories(PlaylistAccount a, ContentType type);
  Future<List<Channel>> getChannels(PlaylistAccount a);
  Future<List<VodItem>> getVodItems(PlaylistAccount a, ContentType type);
  Future<MovieDetail> getMovieDetail(PlaylistAccount a, VodItem item);
  Future<SeriesDetail> getSeriesDetail(PlaylistAccount a, VodItem item);
  Future<List<EpgProgram>> getEpg(PlaylistAccount a, Channel channel);
}

class XtreamRemoteDataSourceImpl implements XtreamRemoteDataSource {
  XtreamRemoteDataSourceImpl(this._http);

  final HttpClient _http;

  Future<dynamic> _api(PlaylistAccount a, String action, [Map<String, String>? extra]) {
    final uri = Uri.parse('${a.url}/player_api.php').replace(queryParameters: {
      'username': a.username,
      'password': a.password,
      'action': action,
      ...?extra,
    });
    return _http.getJson(uri);
  }

  List<Map<String, dynamic>> _list(dynamic body) {
    if (body is List) return body.whereType<Map<String, dynamic>>().toList();
    if (body == null) return const [];
    throw const ParseException();
  }

  @override
  Future<List<Category>> getCategories(PlaylistAccount a, ContentType type) async {
    final action = switch (type) {
      ContentType.live => 'get_live_categories',
      ContentType.movie => 'get_vod_categories',
      ContentType.series => 'get_series_categories',
    };
    return _list(await _api(a, action)).map(XtreamMappers.category).toList();
  }

  @override
  Future<List<Channel>> getChannels(PlaylistAccount a) async {
    final raw = _list(await _api(a, 'get_live_streams'));
    return [for (final (i, j) in raw.indexed) XtreamMappers.channel(j, i + 1)];
  }

  @override
  Future<List<VodItem>> getVodItems(PlaylistAccount a, ContentType type) async {
    final action = type == ContentType.movie ? 'get_vod_streams' : 'get_series';
    return _list(await _api(a, action)).map((j) => XtreamMappers.vod(j, type)).toList();
  }

  @override
  Future<MovieDetail> getMovieDetail(PlaylistAccount a, VodItem item) async {
    final body = await _api(a, 'get_vod_info', {'vod_id': item.id});
    if (body is! Map<String, dynamic>) return MovieDetail(item: item);
    return XtreamMappers.movieDetail(item, body);
  }

  @override
  Future<SeriesDetail> getSeriesDetail(PlaylistAccount a, VodItem item) async {
    final body = await _api(a, 'get_series_info', {'series_id': item.id});
    if (body is! Map<String, dynamic>) throw const ParseException();
    return XtreamMappers.seriesDetail(item, body);
  }

  @override
  Future<List<EpgProgram>> getEpg(PlaylistAccount a, Channel channel) async {
    final body = await _api(a, 'get_simple_data_table', {'stream_id': channel.id});
    final listings = body is Map ? body['epg_listings'] : null;
    if (listings is! List) return const [];
    return listings
        .whereType<Map<String, dynamic>>()
        .map(XtreamMappers.epg)
        .whereType<EpgProgram>()
        .toList()
      ..sort((x, y) => x.start.compareTo(y.start));
  }
}
