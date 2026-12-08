import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/catalog/data/datasources/external_epg_datasource.dart';
import 'package:iptv_player/features/catalog/domain/services/channel_keys.dart';

void main() {
  group('ChannelKeys', () {
    test('afiliada: nome inteiro e depois a rede nacional', () {
      expect(ChannelKeys.of('Globo RBS TV Porto Alegre FHD²'), ['GLOBORBSPORTOALEGRE', 'GLOBO']);
    });

    test('tira acento, tags e o que está entre parênteses', () {
      expect(ChannelKeys.of('São Paulo/SP Cultura HD (Alt)'), ['CULTURA']);
      expect(ChannelKeys.of('Rede TV! SD'), ['REDETV']);
    });

    test('canal "1" também casa sem o número', () {
      expect(ChannelKeys.of('Telecine Action 1'), ['TELECINEACTION1', 'TELECINEACTION']);
    });

    test('SporTV 4 não herda a grade do SporTV; Globo News não vira Globo', () {
      expect(ChannelKeys.of('SporTV 4'), ['SPORTV4']);
      expect(ChannelKeys.of('Globo News'), ['GLOBONEWS']);
    });

    test('logos (loose): começos do nome; marca solta só se conhecida', () {
      expect(ChannelKeys.of('Discovery Turbo HD', loose: true), ['DISCOVERYTURBO', 'DISCOVERY']);
      expect(ChannelKeys.of('Series The Flash', loose: true), ['SERIESTHEFLASH', 'SERIESTHE']);
    });
  });

  group('XMLTV do epg.pw', () {
    test('horário com fuso', () {
      expect(XmltvTime.parse('20261206000000 +0000'),
          DateTime.utc(2026, 12, 6).millisecondsSinceEpoch ~/ 1000);
      expect(XmltvTime.parse('20261206030000 +0300'),
          DateTime.utc(2026, 12, 6).millisecondsSinceEpoch ~/ 1000);
      expect(XmltvTime.parse('lixo'), 0);
    });

    test('desvio medido: gerado às 20:00 "+0000", Last-Modified 12:00 GMT → 8 h', () {
      const xml = '<?xml version="1.0"?><tv date="20261206200000 +0000" generator-info-name="epg.pw">';
      expect(XmltvTime.shanghaiOffset(xml, 'Sun, 06 Dec 2026 12:00:00 GMT'), 8 * 3600);
    });

    test('desvio sem Last-Modified ou sem <tv date> → padrão de 8 h', () {
      expect(XmltvTime.shanghaiOffset('<tv date="20261206200000 +0000">', null), 8 * 3600);
      expect(XmltvTime.shanghaiOffset('<tv>', 'Sun, 06 Dec 2026 12:00:00 GMT'), 8 * 3600);
    });

    test('desvio zerado se o fuso for corrigido', () {
      const xml = '<tv date="20261206120000 +0000">';
      expect(XmltvTime.shanghaiOffset(xml, 'Sun, 06 Dec 2026 12:00:00 GMT'), 0);
    });

    test('parse: corrige o desvio, descarta o que acabou e agrupa pela chave do canal', () {
      const xml = '''
<tv date="20261206200000 +0000">
<channel id="123"><display-name lang="pt">Globo RBS TV</display-name></channel>
<programme start="20261207043000 +0000" stop="20261207053000 +0000" channel="123"><title lang="pt">Jornal &amp; Cia</title><desc>Notícias</desc></programme>
<programme start="20261206180000 +0000" stop="20261206190000 +0000" channel="123"><title>Já passou</title></programme>
</tv>''';
      final now = DateTime.utc(2026, 12, 6, 20).millisecondsSinceEpoch ~/ 1000;
      final map = parseXmltv(xml, 8 * 3600, now);
      expect(map.keys, ['GLOBORBS']);
      final row = map['GLOBORBS']!.single;
      expect(row[0], 'Jornal & Cia');
      expect(row[1], 'Notícias');
      // 04:30 de Xangai marcado como +0000 = 20:30 UTC do dia anterior.
      expect(row[2], DateTime.utc(2026, 12, 6, 20, 30).millisecondsSinceEpoch ~/ 1000);
    });
  });
}
