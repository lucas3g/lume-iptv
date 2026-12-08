import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/catalog/domain/entities/content_type.dart';
import 'package:iptv_player/features/catalog/domain/entities/vod_item.dart';
import 'package:iptv_player/features/highlights/domain/highlight.dart';
import 'package:iptv_player/features/highlights/domain/playlist_matcher.dart';

VodItem movie(String id, String name, {String? poster}) =>
    VodItem(id: id, name: name, type: ContentType.movie, categoryId: '1', poster: poster);

void main() {
  test('nome comparável: sem acento, ano e tags de versão', () {
    expect(PlaylistMatcher.norm('Duna: Parte Dois (2024) [LEG] 4K'), 'duna parte dois');
    expect(PlaylistMatcher.yearOf('Duna (2021) LEG'), '2021');
    expect(PlaylistMatcher.yearOf('Coringa 2019'), '2019');
  });

  test('pelo arquivo do pôster, mesmo com o nome diferente', () {
    final m = PlaylistMatcher([
      movie('1', 'Outro Nome', poster: 'https://image.tmdb.org/t/p/w600/abcdefghijklmnopqrstu.jpg'),
    ]);
    const h = Highlight(tmdbId: 9, isSeries: false, title: 'Filme', poster: '/abcdefghijklmnopqrstu.jpg');
    expect(m.match(h)?.id, '1');
  });

  test('título + ano: dublado antes de legendado e ano errado fica fora', () {
    final m = PlaylistMatcher([
      movie('leg', 'Duna (2021) LEG'),
      movie('dub', 'Duna (2021)'),
      movie('velho', 'Duna (1984)'),
    ]);
    const h = Highlight(tmdbId: 1, isSeries: false, title: 'Duna', year: '2021');
    expect(m.match(h)?.id, 'dub');
    const old = Highlight(tmdbId: 2, isSeries: false, title: 'Duna', year: '1984');
    expect(m.match(old)?.id, 'velho');
  });

  test('começo do nome só com o ano exato', () {
    final m = PlaylistMatcher([movie('1', 'Bob Esponja Calça Quadrada 1999')]);
    const hit = Highlight(tmdbId: 1, isSeries: false, title: 'Bob Esponja', year: '1999');
    const miss = Highlight(tmdbId: 2, isSeries: false, title: 'Bob Esponja', year: '2004');
    expect(m.match(hit)?.id, '1');
    expect(m.match(miss), isNull);
  });

  test('matchHighlights deixa só o que a playlist tem', () {
    final out = matchHighlights(
      const [
        Highlight(tmdbId: 1, isSeries: false, title: 'Duna', year: '2021'),
        Highlight(tmdbId: 2, isSeries: false, title: 'Não Existe', year: '2021'),
      ],
      [movie('dub', 'Duna (2021)')],
      const [],
    );
    expect(out.map((m) => m.item.id), ['dub']);
  });
}
