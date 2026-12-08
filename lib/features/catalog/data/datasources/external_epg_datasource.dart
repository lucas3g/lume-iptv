import 'dart:isolate';

import 'package:http/http.dart' as http;

import '../../domain/entities/epg_program.dart';
import '../../domain/services/channel_keys.dart';
import 'catalog_local_datasource.dart';

/// Guia de fora (epg.pw, canais do Brasil) para o canal que o painel deixa
/// sem grade. Porta do `loadXepg`/`xepgFor` do launcher da TV.
abstract interface class ExternalEpgDataSource {
  /// Programas de agora em diante do canal [channelName]; vazio se não achar.
  Future<List<EpgProgram>> forChannel(String channelName);
}

class ExternalEpgDataSourceImpl implements ExternalEpgDataSource {
  ExternalEpgDataSourceImpl(this._client, this._cache, {DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final http.Client _client;
  final CatalogLocalDataSource _cache;
  final DateTime Function() _now;

  static final url = Uri.parse('https://epg.pw/xmltv/epg_BR.xml');
  static const _ttl = Duration(hours: 6);
  static const _retryAfterFailure = Duration(minutes: 10);
  static const _cacheAccount = '_guia_de_fora';
  static const _cacheKey = 'epg_pw';

  /// chave do canal → [título, descrição, início (s), fim (s)].
  Map<String, List<List<Object>>>? _map;
  DateTime? _loadedAt;
  DateTime? _failedAt;
  Future<void>? _loading;

  @override
  Future<List<EpgProgram>> forChannel(String channelName) async {
    await _ensureLoaded();
    final map = _map;
    if (map == null) return const [];
    final nowSec = _now().millisecondsSinceEpoch ~/ 1000;
    for (final k in ChannelKeys.of(channelName)) {
      final rows = map[k];
      if (rows == null) continue;
      return [
        for (final r in rows)
          if ((r[3] as int) > nowSec)
            EpgProgram(
              title: r[0] as String,
              description: (r[1] as String).isEmpty ? null : r[1] as String,
              start: DateTime.fromMillisecondsSinceEpoch((r[2] as int) * 1000),
              end: DateTime.fromMillisecondsSinceEpoch((r[3] as int) * 1000),
            ),
      ].take(12).toList();
    }
    return const [];
  }

  Future<void> _ensureLoaded() {
    final at = _loadedAt;
    if (_map != null && at != null && _now().difference(at) < _ttl) return Future.value();
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  Future<void> _load() async {
    final cached = await _cache.read(_cacheAccount, _cacheKey);
    if (cached != null && cached.isFresh(_ttl) && _fromJson(cached.data, cached.savedAt)) return;

    final failed = _failedAt;
    if (failed != null && _now().difference(failed) < _retryAfterFailure) {
      if (cached != null) _fromJson(cached.data, cached.savedAt);
      return;
    }
    try {
      final res = await _client.get(url).timeout(const Duration(seconds: 60));
      if (res.statusCode != 200) throw StateError('HTTP ${res.statusCode}');
      final xml = res.body;
      final lastModified = res.headers['last-modified'];
      final nowSec = _now().millisecondsSinceEpoch ~/ 1000;
      final map = await _parseInIsolate(xml, lastModified, nowSec);
      _map = map;
      _loadedAt = _now();
      await _cache.write(_cacheAccount, _cacheKey, map);
    } catch (_) {
      _failedAt = _now();
      // Sem guia novo, o velho ainda serve (o que já passou sai no filtro).
      if (cached != null) _fromJson(cached.data, cached.savedAt);
    }
  }

  // Estático: o isolate não pode levar `this` (o http.Client não atravessa).
  static Future<Map<String, List<List<Object>>>> _parseInIsolate(
    String xml,
    String? lastModified,
    int nowSec,
  ) =>
      Isolate.run(() => parseXmltv(xml, XmltvTime.shanghaiOffset(xml, lastModified), nowSec));

  bool _fromJson(Object? json, DateTime savedAt) {
    if (json is! Map) return false;
    try {
      _map = {
        for (final e in json.entries)
          e.key as String: [
            for (final r in e.value as List) [r[0] as String, r[1] as String, r[2] as int, r[3] as int],
          ],
      };
      _loadedAt = savedAt;
      return true;
    } catch (_) {
      return false;
    }
  }
}

/// Horários do XMLTV.
abstract final class XmltvTime {
  /// O epg.pw grava a hora de Xangai (UTC+8) marcada como +0000: o JN das
  /// 20:30 sai como 07:30 do dia seguinte. O desvio é medido a cada download:
  /// a hora em que o arquivo diz ter sido gerado (`<tv date>`) menos o
  /// Last-Modified real do servidor, em horas cheias. Se um dia corrigirem o
  /// fuso, a conta dá 0 sozinha. Sem Last-Modified, fica o desvio de hoje.
  static const defaultOffset = 8 * 3600;

  static int shanghaiOffset(String xml, String? lastModified) {
    final head = xml.length > 600 ? xml.substring(0, 600) : xml;
    final generated = RegExp(r'<tv[^>]*\bdate="([^"]*)"').firstMatch(head);
    final real = lastModified == null ? null : _parseHttpDate(lastModified);
    final g = generated == null ? 0 : parse(generated.group(1)!);
    if (g == 0 || real == null) return defaultOffset;
    final h = ((g - real.millisecondsSinceEpoch / 1000) / 3600).round();
    return h >= -12 && h <= 14 ? h * 3600 : defaultOffset;
  }

  /// `20261206000000 +0000` → segundos desde 1970 (0 se inválido).
  static int parse(String s) {
    final m = RegExp(r'^(\d{4})(\d\d)(\d\d)(\d\d)(\d\d)(\d\d)\s*([+-])(\d\d)(\d\d)').firstMatch(s);
    if (m == null) return 0;
    int g(int i) => int.parse(m.group(i)!);
    final utc = DateTime.utc(g(1), g(2), g(3), g(4), g(5), g(6)).millisecondsSinceEpoch ~/ 1000;
    final tz = g(8) * 3600 + g(9) * 60;
    return utc - (m.group(7) == '+' ? tz : -tz);
  }

  static const _months = {
    'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4, 'May': 5, 'Jun': 6,
    'Jul': 7, 'Aug': 8, 'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12,
  };

  /// `Sun, 06 Dec 2026 12:00:00 GMT`.
  static DateTime? _parseHttpDate(String s) {
    final m = RegExp(r'(\d{1,2}) (\w{3}) (\d{4}) (\d\d):(\d\d):(\d\d)').firstMatch(s);
    final month = m == null ? null : _months[m.group(2)];
    if (m == null || month == null) return null;
    int g(int i) => int.parse(m.group(i)!);
    return DateTime.utc(g(3), month, g(1), g(4), g(5), g(6));
  }
}

String _xmlText(String s) => s
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&amp;', '&');

/// XMLTV → chave do canal → programas que ainda não acabaram, em ordem.
/// Com mais de um canal na mesma chave, fica o de grade mais longa.
Map<String, List<List<Object>>> parseXmltv(String xml, int offset, int nowSec) {
  final names = <String, String>{};
  for (final m in RegExp(r'<channel id="([^"]*)">[\s\S]*?<display-name[^>]*>([^<]*)<').allMatches(xml)) {
    names[m.group(1)!] = _xmlText(m.group(2)!);
  }
  final progs = <String, List<List<Object>>>{};
  final attr = RegExp(r'(channel|start|stop)="([^"]*)"');
  final title = RegExp(r'<title[^>]*>([\s\S]*?)</title>');
  final desc = RegExp(r'<desc[^>]*>([\s\S]*?)</desc>');
  for (final m in RegExp(r'<programme ([^>]*)>([\s\S]*?)</programme>').allMatches(xml)) {
    final a = {for (final x in attr.allMatches(m.group(1)!)) x.group(1)!: x.group(2)!};
    final ch = a['channel'], st = a['start'], sp = a['stop'];
    if (ch == null || st == null || sp == null) continue;
    final stop = XmltvTime.parse(sp) - offset;
    if (stop <= nowSec) continue;
    final body = m.group(2)!;
    final t = title.firstMatch(body), d = desc.firstMatch(body);
    final text = d == null ? '' : _xmlText(d.group(1)!);
    (progs[ch] ??= []).add([
      t == null ? '' : _xmlText(t.group(1)!),
      text.length > 400 ? text.substring(0, 400) : text,
      XmltvTime.parse(st) - offset,
      stop,
    ]);
  }
  final map = <String, List<List<Object>>>{};
  progs.forEach((id, list) {
    final k = ChannelKeys.words(names[id]).join();
    if (k.isEmpty) return;
    if (map[k] == null || map[k]!.length < list.length) {
      map[k] = list..sort((x, y) => (x[2] as int).compareTo(y[2] as int));
    }
  });
  return map;
}
