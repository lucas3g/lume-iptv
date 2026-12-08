import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/result.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/channel.dart';
import '../../domain/entities/content_type.dart';
import '../../domain/entities/epg_program.dart';
import '../../domain/entities/vod_detail.dart';
import '../../domain/entities/vod_item.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../datasources/catalog_local_datasource.dart';
import '../datasources/external_epg_datasource.dart';
import '../datasources/m3u_parser.dart';
import '../datasources/m3u_remote_datasource.dart';
import '../datasources/xtream_remote_datasource.dart';
import '../models/catalog_json.dart';

/// Escolhe a fonte (Xtream ou M3U) pela conta e resolve as listas em camadas:
/// memória → disco (se dentro de [maxAge]) → rede. Se a rede falhar, usa a
/// cópia em disco mesmo vencida, para o app abrir offline.
class CatalogRepositoryImpl implements CatalogRepository {
  CatalogRepositoryImpl(
    this._xtream,
    this._m3u,
    this._local, {
    this.maxAge = const Duration(hours: 12),
    ExternalEpgDataSource? externalEpg,
  }) : _externalEpg = externalEpg; // ignore: prefer_initializing_formals

  final XtreamRemoteDataSource _xtream;
  final M3uRemoteDataSource _m3u;
  final CatalogLocalDataSource _local;
  final Duration maxAge;
  final ExternalEpgDataSource? _externalEpg;

  final _memory = <String, Object>{};
  final _inflight = <String, Future<Object>>{};

  /// Gravações em disco enfileiradas por conta, para que [invalidate]
  /// não seja desfeito por uma gravação ainda pendente.
  final _writes = <String, Future<void>>{};

  void _enqueueWrite(String accountId, String key, Object json) {
    final previous = _writes[accountId] ?? Future<void>.value();
    _writes[accountId] = previous
        .then((_) => _local.write(accountId, key, json))
        .catchError((Object _) {});
  }

  Future<Result<T>> _guard<T>(Future<T> Function() run) async {
    try {
      return Success(await run());
    } on AuthException {
      return const Error(AuthFailure());
    } on NetworkException catch (e) {
      return Error(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Error(ServerFailure(e.message, statusCode: e.statusCode));
    } on ParseException catch (e) {
      return Error(ParseFailure(e.message));
    } catch (e) {
      return Error(ServerFailure('Erro inesperado: $e'));
    }
  }

  /// Cache em memória por chave, com deduplicação de cargas concorrentes.
  Future<T> _memoized<T extends Object>(String memKey, Future<T> Function() load) async {
    final hit = _memory[memKey];
    if (hit is T) return hit;
    final pending = _inflight[memKey];
    if (pending != null) return await pending as T;

    final future = load();
    _inflight[memKey] = future;
    try {
      final value = await future;
      _memory[memKey] = value;
      return value;
    } finally {
      _inflight.remove(memKey);
    }
  }

  /// Lista persistida em disco: memória → disco fresco → rede → disco vencido.
  Future<T> _persisted<T extends Object>(
    PlaylistAccount a,
    String key, {
    required Future<T> Function() fetch,
    required Object Function(T value) toJson,
    required T Function(Object? json) fromJson,
  }) {
    return _memoized('${a.id}:$key', () async {
      final cached = await _local.read(a.id, key);
      T? decode() {
        if (cached == null) return null;
        try {
          return fromJson(cached.data);
        } catch (_) {
          return null;
        }
      }

      if (cached != null && cached.isFresh(maxAge)) {
        final value = decode();
        if (value != null) return value;
      }
      try {
        final fresh = await fetch();
        // Gravação em segundo plano: não atrasa a exibição.
        _enqueueWrite(a.id, key, toJson(fresh));
        return fresh;
      } catch (_) {
        final stale = decode();
        if (stale != null) return stale;
        rethrow;
      }
    });
  }

  Future<M3uCatalog> _m3uCatalog(PlaylistAccount a) => _persisted(
        a,
        'm3u',
        fetch: () => _m3u.load(a.url),
        toJson: CatalogJson.m3u,
        fromJson: (j) => CatalogJson.m3uFrom(j! as Map<String, dynamic>),
      );

  @override
  Future<Result<List<Category>>> getCategories(PlaylistAccount a, ContentType type) =>
      _guard(() async {
        if (!a.isXtream) {
          final c = await _m3uCatalog(a);
          return switch (type) {
            ContentType.live => c.liveCategories,
            ContentType.movie => c.movieCategories,
            ContentType.series => c.seriesCategories,
          };
        }
        return _persisted(
          a,
          'categories_${type.name}',
          fetch: () => _xtream.getCategories(a, type),
          toJson: (v) => CatalogJson.list(v, CatalogJson.category),
          fromJson: (j) => CatalogJson.listFrom(j, CatalogJson.categoryFrom),
        );
      });

  @override
  Future<Result<List<Channel>>> getChannels(PlaylistAccount a) => _guard(() async {
        if (!a.isXtream) return (await _m3uCatalog(a)).channels;
        return _persisted(
          a,
          'channels',
          fetch: () => _xtream.getChannels(a),
          toJson: (v) => CatalogJson.list(v, CatalogJson.channel),
          fromJson: (j) => CatalogJson.listFrom(j, CatalogJson.channelFrom),
        );
      });

  @override
  Future<Result<List<VodItem>>> getVodItems(PlaylistAccount a, ContentType type) =>
      _guard(() async {
        if (!a.isXtream) {
          final c = await _m3uCatalog(a);
          return type == ContentType.movie ? c.movies : c.series;
        }
        return _persisted(
          a,
          'vod_${type.name}',
          fetch: () async {
            final items = await _xtream.getVodItems(a, type);
            // Mais recentes primeiro, como no original.
            return items..sort((x, y) => (y.added ?? 0).compareTo(x.added ?? 0));
          },
          toJson: (v) => CatalogJson.list(v, CatalogJson.vod),
          fromJson: (j) => CatalogJson.listFrom(j, CatalogJson.vodFrom),
        );
      });

  // Detalhes e EPG mudam com frequência e são pequenos: só memória.

  @override
  Future<Result<MovieDetail>> getMovieDetail(PlaylistAccount a, VodItem item) =>
      _guard(() async {
        if (!a.isXtream) return MovieDetail(item: item);
        return _memoized('${a.id}:movie:${item.id}', () => _xtream.getMovieDetail(a, item));
      });

  @override
  Future<Result<SeriesDetail>> getSeriesDetail(PlaylistAccount a, VodItem item) =>
      _guard(() async {
        if (!a.isXtream) {
          final c = await _m3uCatalog(a);
          return SeriesDetail(item: item, seasons: c.seriesEpisodes[item.id] ?? const []);
        }
        return _memoized('${a.id}:series:${item.id}', () => _xtream.getSeriesDetail(a, item));
      });

  @override
  Future<Result<List<EpgProgram>>> getEpg(PlaylistAccount a, Channel channel) =>
      _guard(() async {
        final own = a.isXtream ? await _xtream.getEpg(a, channel) : const <EpgProgram>[];
        final now = DateTime.now();
        if (own.any((p) => p.end.isAfter(now))) return own;
        // Painel sem grade daqui em diante: guia de fora (epg.pw).
        final external = _externalEpg;
        if (external == null) return own;
        try {
          final outside = await external.forChannel(channel.name);
          return outside.isEmpty ? own : [...own, ...outside];
        } catch (_) {
          return own;
        }
      });

  @override
  Future<void> invalidate(String accountId) async {
    _memory.removeWhere((k, _) => k.startsWith('$accountId:'));
    await _writes.remove(accountId);
    await _local.clear(accountId);
  }
}
