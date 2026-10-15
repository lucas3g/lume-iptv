import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/core/error/exceptions.dart';
import 'package:iptv_player/core/utils/result.dart';
import 'package:iptv_player/features/account/domain/entities/playlist_account.dart';
import 'package:iptv_player/features/catalog/data/datasources/catalog_local_datasource.dart';
import 'package:iptv_player/features/catalog/data/datasources/m3u_parser.dart';
import 'package:iptv_player/features/catalog/data/datasources/m3u_remote_datasource.dart';
import 'package:iptv_player/features/catalog/data/datasources/xtream_remote_datasource.dart';
import 'package:iptv_player/features/catalog/data/repositories/catalog_repository_impl.dart';
import 'package:iptv_player/features/catalog/domain/entities/category.dart';
import 'package:iptv_player/features/catalog/domain/entities/channel.dart';
import 'package:iptv_player/features/catalog/domain/entities/content_type.dart';
import 'package:iptv_player/features/catalog/domain/entities/epg_program.dart';
import 'package:iptv_player/features/catalog/domain/entities/vod_detail.dart';
import 'package:iptv_player/features/catalog/domain/entities/vod_item.dart';

/// Remoto falso que conta chamadas e pode simular queda de rede.
class _FakeXtream implements XtreamRemoteDataSource {
  int channelCalls = 0;
  bool offline = false;
  List<Channel> channels = const [
    Channel(id: '1', num: 1, name: 'Canal 1', categoryId: 'a', hasArchive: true),
  ];

  @override
  Future<List<Channel>> getChannels(PlaylistAccount a) async {
    channelCalls++;
    if (offline) throw const NetworkException('offline');
    return channels;
  }

  @override
  Future<List<Category>> getCategories(PlaylistAccount a, ContentType type) async => const [];
  @override
  Future<List<VodItem>> getVodItems(PlaylistAccount a, ContentType type) async => const [];
  @override
  Future<MovieDetail> getMovieDetail(PlaylistAccount a, VodItem item) => throw UnimplementedError();
  @override
  Future<SeriesDetail> getSeriesDetail(PlaylistAccount a, VodItem item) =>
      throw UnimplementedError();
  @override
  Future<List<EpgProgram>> getEpg(PlaylistAccount a, Channel channel) async => const [];
}

class _FakeM3u implements M3uRemoteDataSource {
  int calls = 0;

  @override
  Future<M3uCatalog> load(String url) async {
    calls++;
    return parseM3u('''
#EXTM3U
#EXTINF:-1 group-title="Abertos",Canal A
http://s/1.ts
#EXTINF:-1 group-title="Séries",Show S01 E01
http://s/series/1.mkv
''');
  }
}

const _xtream = PlaylistAccount(
  id: 'x1',
  name: 'x',
  type: PlaylistType.xtream,
  url: 'http://srv',
  username: 'u',
  password: 'p',
);
const _m3u = PlaylistAccount(id: 'm1', name: 'm', type: PlaylistType.m3u, url: 'http://l.m3u');

void main() {
  late Directory tmp;
  late CatalogLocalDataSourceImpl local;
  late _FakeXtream xtream;
  late _FakeM3u m3u;

  CatalogRepositoryImpl newRepo({Duration maxAge = const Duration(hours: 12)}) =>
      CatalogRepositoryImpl(xtream, m3u, local, maxAge: maxAge);

  /// Espera a gravação em segundo plano terminar.
  Future<void> flushWrites(String accountId, String key) async {
    for (var i = 0; i < 100 && await local.read(accountId, key) == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('catalog_cache_test');
    local = CatalogLocalDataSourceImpl(() async => tmp);
    xtream = _FakeXtream();
    m3u = _FakeM3u();
  });

  tearDown(() => tmp.delete(recursive: true));

  test('segunda abertura do app usa a lista salva, sem rede', () async {
    final first = await newRepo().getChannels(_xtream);
    expect((first as Success).value, hasLength(1));
    await flushWrites('x1', 'channels');

    // Novo repositório = app reaberto (memória vazia).
    final second = await newRepo().getChannels(_xtream);
    expect((second as Success<List<Channel>>).value.single.name, 'Canal 1');
    expect(second.value.single.hasArchive, isTrue);
    expect(xtream.channelCalls, 1);
  });

  test('cache vencido busca de novo na rede', () async {
    await newRepo().getChannels(_xtream);
    await flushWrites('x1', 'channels');
    xtream.channels = const [Channel(id: '2', num: 1, name: 'Novo', categoryId: 'a')];

    final result = await newRepo(maxAge: Duration.zero).getChannels(_xtream);
    expect((result as Success<List<Channel>>).value.single.name, 'Novo');
    expect(xtream.channelCalls, 2);
  });

  test('sem rede, usa a lista salva mesmo vencida', () async {
    await newRepo().getChannels(_xtream);
    await flushWrites('x1', 'channels');
    xtream.offline = true;

    final result = await newRepo(maxAge: Duration.zero).getChannels(_xtream);
    expect((result as Success<List<Channel>>).value.single.name, 'Canal 1');
  });

  test('sem rede e sem cache, retorna falha', () async {
    xtream.offline = true;
    expect(await newRepo().getChannels(_xtream), isA<Error<List<Channel>>>());
  });

  test('Recarregar apaga o cache e força nova busca', () async {
    final repo = newRepo();
    await repo.getChannels(_xtream);
    await flushWrites('x1', 'channels');
    await repo.invalidate('x1');

    expect(await local.read('x1', 'channels'), isNull);
    await repo.getChannels(_xtream);
    expect(xtream.channelCalls, 2);
    await repo.invalidate('x1'); // aguarda a gravação pendente antes do tearDown
  });

  test('M3U: baixa uma vez para categorias e canais e restaura séries do disco', () async {
    final repo = newRepo();
    await Future.wait([
      repo.getCategories(_m3u, ContentType.live),
      repo.getChannels(_m3u),
    ]);
    expect(m3u.calls, 1);
    await flushWrites('m1', 'm3u');

    final reopened = newRepo();
    final series = await reopened.getVodItems(_m3u, ContentType.series);
    final show = (series as Success<List<VodItem>>).value.single;
    final detail = await reopened.getSeriesDetail(_m3u, show);
    expect((detail as Success<SeriesDetail>).value.allEpisodes.single.directUrl,
        'http://s/series/1.mkv');
    expect(m3u.calls, 1);
  });
}
