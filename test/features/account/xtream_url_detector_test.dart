import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/account/domain/services/xtream_url_detector.dart';

void main() {
  group('XtreamUrlDetector', () {
    test('reconhece get.php com username e password', () {
      final c = XtreamUrlDetector.detect(
        'http://srv.example.com:8080/get.php?username=joao&password=123&type=m3u_plus',
      );
      expect(c, isNotNull);
      expect(c!.host, 'http://srv.example.com:8080');
      expect(c.username, 'joao');
      expect(c.password, '123');
    });

    test('reconhece formato XUI /playlist/U/P', () {
      final c = XtreamUrlDetector.detect('https://srv.example.com/playlist/ana/abc/m3u_plus');
      expect(c?.host, 'https://srv.example.com');
      expect(c?.username, 'ana');
      expect(c?.password, 'abc');
    });

    test('reconhece /m3u-ts/U/P', () {
      final c = XtreamUrlDetector.detect('http://srv.example.com/m3u-ts/u1/p1');
      expect(c?.username, 'u1');
      expect(c?.password, 'p1');
    });

    test('ignora M3U comum', () {
      expect(XtreamUrlDetector.detect('https://example.com/lista.m3u'), isNull);
      expect(XtreamUrlDetector.detect('não é url'), isNull);
    });
  });
}
