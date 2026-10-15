import 'dart:convert';

import 'package:iptv_player/core/di/injection.dart';
import 'package:iptv_player/core/utils/result.dart';
import 'package:iptv_player/features/account/domain/entities/playlist_account.dart';
import 'package:iptv_player/features/catalog/domain/entities/category.dart';
import 'package:iptv_player/features/catalog/domain/entities/channel.dart';
import 'package:iptv_player/features/catalog/domain/entities/content_type.dart';
import 'package:iptv_player/features/catalog/domain/entities/epg_program.dart';
import 'package:iptv_player/features/catalog/domain/entities/vod_detail.dart';
import 'package:iptv_player/features/catalog/domain/entities/vod_item.dart';
import 'package:iptv_player/features/catalog/domain/repositories/catalog_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Catálogo em memória para testes de tela (sem rede).
class FakeCatalogRepository implements CatalogRepository {
  static const movie = VodItem(
    id: 'm1',
    name: 'Filme de Teste',
    type: ContentType.movie,
    categoryId: 'acao',
    year: '2024',
    rating: 7.5,
  );
  static const series = VodItem(
    id: 's1',
    name: 'Série de Teste',
    type: ContentType.series,
    categoryId: 'drama',
  );

  @override
  Future<Result<List<Category>>> getCategories(PlaylistAccount a, ContentType type) async =>
      Success(switch (type) {
        ContentType.live => const [Category(id: 'news', name: 'Notícias')],
        ContentType.movie => const [
            Category(id: 'acao', name: 'Ação'),
            Category(id: 'adult', name: 'Adultos XXX'),
          ],
        ContentType.series => const [Category(id: 'drama', name: 'Drama')],
      });

  @override
  Future<Result<List<Channel>>> getChannels(PlaylistAccount a) async => const Success([
        Channel(id: '1', num: 1, name: 'Canal Um', categoryId: 'news'),
      ]);

  @override
  Future<Result<List<VodItem>>> getVodItems(PlaylistAccount a, ContentType type) async =>
      Success(type == ContentType.movie ? const [movie] : const [series]);

  @override
  Future<Result<MovieDetail>> getMovieDetail(PlaylistAccount a, VodItem item) async =>
      Success(MovieDetail(
        item: item,
        description: 'Sinopse do filme.',
        genre: 'Ação',
        duration: const Duration(minutes: 100),
      ));

  @override
  Future<Result<SeriesDetail>> getSeriesDetail(PlaylistAccount a, VodItem item) async =>
      Success(SeriesDetail(
        item: item,
        description: 'Sinopse da série.',
        seasons: const [
          Season(number: 1, episodes: [
            Episode(id: 'e1', season: 1, number: 1, title: 'Piloto'),
            Episode(id: 'e2', season: 1, number: 2, title: 'Segundo'),
          ]),
          Season(number: 2, episodes: [
            Episode(id: 'e3', season: 2, number: 1, title: 'Volta'),
          ]),
        ],
      ));

  @override
  Future<Result<List<EpgProgram>>> getEpg(PlaylistAccount a, Channel channel) async =>
      const Success([]);

  @override
  Future<void> invalidate(String accountId) async {}
}

/// Configura o get_it real com preferências simuladas e catálogo falso.
Future<void> setUpTestDependencies({bool withAccount = true}) async {
  await getIt.reset();
  SharedPreferences.setMockInitialValues({
    if (withAccount) ...{
      'accounts': jsonEncode([
        {'id': 'a1', 'name': 'Lista Teste', 'type': 'm3u', 'url': 'http://exemplo/lista.m3u'},
      ]),
      'selected_account': 'a1',
    },
  });
  await configureDependencies();
  getIt.allowReassignment = true;
  getIt.registerLazySingleton<CatalogRepository>(FakeCatalogRepository.new);
}
