import 'dart:convert';
import 'dart:isolate';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/result.dart';
import '../../account/domain/entities/playlist_account.dart';
import '../../catalog/domain/entities/content_type.dart';
import '../../catalog/domain/entities/vod_item.dart';
import '../../catalog/domain/usecases/catalog_usecases.dart';
import '../domain/highlight.dart';
import '../domain/playlist_matcher.dart';

/// Destaques do TMDB (em alta na semana) que existem na playlist.
/// A chave do TMDB é digitada em Configurações; sem ela, não há destaques.
class HighlightsRepository {
  HighlightsRepository(this._client, this._prefs, this._getItems);

  final http.Client _client;
  final SharedPreferences _prefs;
  final GetVodItems _getItems;

  static const _keyPref = 'tmdb_key';
  static const _ttl = Duration(hours: 6);

  final _cache = <String, (DateTime, List<MatchedHighlight>)>{};

  String get apiKey => _prefs.getString(_keyPref) ?? '';

  Future<void> saveApiKey(String key) async {
    _cache.clear();
    final k = key.trim();
    if (k.isEmpty) {
      await _prefs.remove(_keyPref);
    } else {
      await _prefs.setString(_keyPref, k);
    }
  }

  Future<List<MatchedHighlight>> load(PlaylistAccount account) async {
    if (apiKey.isEmpty) return const [];
    final hit = _cache[account.id];
    if (hit != null && DateTime.now().difference(hit.$1) < _ttl) return hit.$2;

    final results = await Future.wait([
      _trending('movie'),
      _trending('tv'),
      _getItems(CatalogParams(account, ContentType.movie)),
      _getItems(CatalogParams(account, ContentType.series)),
    ]);
    final movies = results[0] as List<Highlight>;
    final shows = results[1] as List<Highlight>;
    List<VodItem> items(Object r) => r is Success<List<VodItem>> ? r.value : const [];
    final movieItems = items(results[2]), seriesItems = items(results[3]);

    // Alterna filme e série, como a faixa de destaques da TV.
    final picks = <Highlight>[
      for (var i = 0; i < movies.length || i < shows.length; i++) ...[
        if (i < movies.length) movies[i],
        if (i < shows.length) shows[i],
      ],
    ];
    final matched = await _matchInIsolate(picks, movieItems, seriesItems);
    _cache[account.id] = (DateTime.now(), matched);
    return matched;
  }

  // Estático: o isolate não pode levar `this` (o http.Client não atravessa).
  static Future<List<MatchedHighlight>> _matchInIsolate(
    List<Highlight> picks,
    List<VodItem> movies,
    List<VodItem> series,
  ) =>
      Isolate.run(() => matchHighlights(picks, movies, series));

  /// O "API Read Access Token" é um JWT longo (Bearer); a "API Key" tem 32 caracteres.
  Future<List<Highlight>> _trending(String kind) async {
    final key = apiKey;
    final v4 = key.length > 40;
    final uri = Uri.https('api.themoviedb.org', '/3/trending/$kind/week', {
      'language': 'pt-BR',
      if (!v4) 'api_key': key,
    });
    try {
      final res = await _client
          .get(uri, headers: v4 ? {'Authorization': 'Bearer $key'} : null)
          .timeout(const Duration(seconds: 20));
      if (res.statusCode != 200) return const [];
      final results = (jsonDecode(res.body) as Map<String, dynamic>)['results'];
      if (results is! List) return const [];
      return [
        for (final o in results.whereType<Map<String, dynamic>>().take(20))
          if ((o['backdrop_path'] as String?)?.isNotEmpty ?? false)
            Highlight(
              tmdbId: (o['id'] as num).toInt(),
              isSeries: kind == 'tv',
              title: (o['title'] ?? o['name'] ?? '') as String,
              originalTitle: (o['original_title'] ?? o['original_name'] ?? '') as String,
              year: ((o['release_date'] ?? o['first_air_date'] ?? '') as String).padRight(4).substring(0, 4).trim(),
              overview: (o['overview'] ?? '') as String,
              backdrop: o['backdrop_path'] as String,
              poster: (o['poster_path'] ?? '') as String,
            ),
      ];
    } catch (_) {
      return const [];
    }
  }
}
