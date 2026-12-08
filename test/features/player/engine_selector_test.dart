import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/player/domain/services/engine_selector.dart';

void main() {
  test('AVPlayer: HLS e contêineres da Apple', () {
    expect(EngineSelector.prefersAvPlayer('http://h/live/u/p/123.m3u8'), isTrue);
    expect(EngineSelector.prefersAvPlayer('http://h/movie/u/p/9.MP4'), isTrue);
    expect(EngineSelector.prefersAvPlayer('http://h/series/u/p/7.m4v?r=1'), isTrue);
    expect(EngineSelector.prefersAvPlayer('http://h/movie/u/p/9.mov'), isTrue);
  });

  test('media_kit: MKV, AVI, TS e URL sem extensão', () {
    expect(EngineSelector.prefersAvPlayer('http://h/movie/u/p/9.mkv'), isFalse);
    expect(EngineSelector.prefersAvPlayer('http://h/movie/u/p/9.avi'), isFalse);
    expect(EngineSelector.prefersAvPlayer('http://h/live/u/p/123.ts'), isFalse);
    expect(EngineSelector.prefersAvPlayer('http://h.com/u/p/123'), isFalse);
    expect(EngineSelector.prefersAvPlayer('http://h.com.br/u/p/123'), isFalse);
  });
}
