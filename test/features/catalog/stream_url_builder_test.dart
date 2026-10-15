import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/account/domain/entities/playlist_account.dart';
import 'package:iptv_player/features/catalog/domain/entities/channel.dart';
import 'package:iptv_player/features/catalog/domain/entities/content_type.dart';
import 'package:iptv_player/features/catalog/domain/entities/epg_program.dart';
import 'package:iptv_player/features/catalog/domain/entities/vod_detail.dart';
import 'package:iptv_player/features/catalog/domain/entities/vod_item.dart';
import 'package:iptv_player/features/catalog/domain/services/stream_url_builder.dart';

void main() {
  const builder = StreamUrlBuilder();
  const xtream = PlaylistAccount(
    id: '1',
    name: 'x',
    type: PlaylistType.xtream,
    url: 'http://srv:8080',
    username: 'u',
    password: 'p',
  );
  const channel = Channel(id: '42', num: 1, name: 'Canal', categoryId: 'c');

  test('live respeita o formato escolhido', () {
    expect(builder.live(xtream, channel, StreamFormat.ts), 'http://srv:8080/live/u/p/42.ts');
    expect(builder.live(xtream, channel, StreamFormat.m3u8), 'http://srv:8080/live/u/p/42.m3u8');
    expect(builder.live(xtream, channel, StreamFormat.auto), 'http://srv:8080/u/p/42');
  });

  test('filme usa container_extension', () {
    const movie = VodItem(
      id: '7',
      name: 'F',
      type: ContentType.movie,
      categoryId: 'c',
      containerExtension: 'mkv',
    );
    expect(builder.movie(xtream, movie), 'http://srv:8080/movie/u/p/7.mkv');
    expect(builder.movie(xtream, movie, extension: 'mp4'), 'http://srv:8080/movie/u/p/7.mp4');
  });

  test('episódio prefere direct_source', () {
    const ep = Episode(id: '9', season: 1, number: 1, title: 't', containerExtension: 'mp4');
    expect(builder.episode(xtream, ep), 'http://srv:8080/series/u/p/9.mp4');
    const direct = Episode(id: '9', season: 1, number: 1, title: 't', directUrl: 'http://cdn/x.mp4');
    expect(builder.episode(xtream, direct), 'http://cdn/x.mp4');
  });

  test('catch-up monta /timeshift com duração e início', () {
    final program = EpgProgram(
      title: 'Jornal',
      start: DateTime(2026, 3, 5, 20, 30),
      end: DateTime(2026, 3, 5, 21, 15),
      hasArchive: true,
    );
    expect(
      builder.catchup(xtream, channel, program),
      'http://srv:8080/timeshift/u/p/45/2026-03-05:20-30/42.ts',
    );
  });

  test('M3U usa a URL direta do item', () {
    const m3u = PlaylistAccount(id: '2', name: 'm', type: PlaylistType.m3u, url: 'http://l.m3u');
    const ch = Channel(id: 'ch_1', num: 1, name: 'a', categoryId: 'c', directUrl: 'http://s/1.ts');
    expect(builder.live(m3u, ch, StreamFormat.m3u8), 'http://s/1.ts');
  });
}
