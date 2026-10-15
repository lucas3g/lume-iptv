import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/catalog/data/datasources/m3u_parser.dart';

const _sample = '''
#EXTM3U
#EXTINF:-1 tvg-id="globo.br" tvg-logo="http://logo/globo.png" group-title="Abertos",Globo HD
http://srv/live/u/p/1.ts
#EXTINF:-1 group-title="Abertos",SBT
http://srv/live/u/p/2.ts
#EXTINF:-1 tvg-logo="http://img/f.jpg" group-title="Filmes Ação",Filme Teste (2020)
http://srv/movie/u/p/10.mp4
#EXTINF:-1 group-title="Séries",Minha Série S01 E02
http://srv/series/u/p/100.mkv
#EXTINF:-1 group-title="Séries",Minha Série S01E01
http://srv/series/u/p/99.mkv
#EXTINF:-1 group-title="Séries",Minha Série S02 E01
http://srv/series/u/p/200.mkv
''';

void main() {
  final catalog = parseM3u(_sample);

  test('separa canais ao vivo com atributos tvg', () {
    expect(catalog.channels, hasLength(2));
    final globo = catalog.channels.first;
    expect(globo.name, 'Globo HD');
    expect(globo.num, 1);
    expect(globo.epgId, 'globo.br');
    expect(globo.logo, 'http://logo/globo.png');
    expect(globo.categoryId, 'Abertos');
    expect(globo.directUrl, 'http://srv/live/u/p/1.ts');
    expect(catalog.liveCategories.map((c) => c.name), ['Abertos']);
  });

  test('identifica filmes pela URL', () {
    expect(catalog.movies, hasLength(1));
    expect(catalog.movies.single.name, 'Filme Teste (2020)');
    expect(catalog.movieCategories.single.name, 'Filmes Ação');
  });

  test('agrupa episódios por série e temporada, em ordem', () {
    expect(catalog.series, hasLength(1));
    final serie = catalog.series.single;
    expect(serie.name, 'Minha Série');
    final seasons = catalog.seriesEpisodes[serie.id]!;
    expect(seasons.map((s) => s.number), [1, 2]);
    expect(seasons.first.episodes.map((e) => e.number), [1, 2]);
    expect(seasons.first.episodes.first.directUrl, 'http://srv/series/u/p/99.mkv');
  });
}
