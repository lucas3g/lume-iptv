import '../../catalog/domain/entities/content_type.dart';
import '../../catalog/domain/entities/vod_item.dart';
import 'highlight.dart';

/// Cruza destaques do TMDB com a playlist, como o launcher da TV
/// (`iptv-core.js`): primeiro pelo arquivo do pôster (a playlist costuma usar
/// os pôsteres do TMDB), depois título + ano, depois começo do nome com o ano
/// exato ("Bob Esponja" → "Bob Esponja Calça Quadrada 1999").
class PlaylistMatcher {
  PlaylistMatcher(List<VodItem> items) {
    for (final o in items) {
      final pk = posterKey(o.poster);
      if (pk.isNotEmpty) (_byPoster[pk] ??= []).add(o);
      final t = norm(o.name);
      if (t.isNotEmpty) (_byTitle[t] ??= []).add(o);
    }
    _keys = _byTitle.keys.toList()..sort();
  }

  final _byPoster = <String, List<VodItem>>{};
  final _byTitle = <String, List<VodItem>>{};
  late final List<String> _keys;

  static final _tags = RegExp(
    r'\b(leg|legendado|dub|dublado|dual|4k|uhd|fhd|hd|sd|hdr|cam|ts|3d|nacional|cinema|ext|extendida|extended)\b',
  );
  static const _accents = {
    'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
    'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', 'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
    'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n',
  };

  static String yearOf(String s) {
    final m = RegExp(r'\((19|20)\d\d\)').firstMatch(s) ??
        RegExp(r'\s((19|20)\d\d)\s*(\b[a-z0-9]{2,3}\b\s*)*$', caseSensitive: false).firstMatch(s);
    if (m == null) return '';
    final digits = m.group(0)!.replaceAll(RegExp(r'\D'), '');
    return digits.length >= 4 ? digits.substring(0, 4) : '';
  }

  /// Nome comparável: minúsculo, sem acento, sem ano, sem tags de versão.
  static String norm(String? s) {
    var t = (s ?? '').toLowerCase().split('').map((c) => _accents[c] ?? c).join();
    t = t
        .replaceAll(RegExp(r"['’`]"), '')
        .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
        .replaceAll(RegExp(r'\((19|20)\d\d\)'), ' ')
        .replaceAll('&', ' e ')
        .replaceAll(_tags, ' ')
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
    return t.replaceFirst(RegExp(r'\s(19|20)\d\d$'), '').trim();
  }

  static String posterKey(String? url) =>
      RegExp(r'/([A-Za-z0-9]{20,})\.(jpg|png|webp)').firstMatch(url ?? '')?.group(1) ?? '';

  static String _itemYear(VodItem o) =>
      o.type == ContentType.series && (o.year ?? '').isNotEmpty ? o.year! : yearOf(o.name);

  /// A melhor versão: ano certo, dublada antes de legendada, comum antes de 4K/cinema.
  static VodItem? _best(List<VodItem> cands, String year) {
    VodItem? best;
    var bestScore = -1 << 30;
    for (final o in cands) {
      final y = _itemYear(o);
      var s = 0;
      if (year.isNotEmpty && y.isNotEmpty) {
        final d = (int.parse(y) - int.parse(year)).abs();
        if (d > 1) continue;
        s += d == 0 ? 3 : 1;
      }
      if (RegExp(r'\bleg\b|legendado', caseSensitive: false).hasMatch(o.name)) s -= 2;
      if (RegExp(r'\b4k\b|uhd|\bcine(ma)?\b', caseSensitive: false).hasMatch(o.name)) s -= 1;
      if (s > bestScore) {
        bestScore = s;
        best = o;
      }
    }
    return best;
  }

  List<VodItem> _withPrefix(String pre) {
    var lo = 0, hi = _keys.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_keys[mid].compareTo(pre) < 0) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return [
      for (var i = lo; i < _keys.length && _keys[i].startsWith(pre); i++) ..._byTitle[_keys[i]]!,
    ];
  }

  VodItem? match(Highlight h) {
    final pk = posterKey(h.poster);
    var hit = pk.isNotEmpty && _byPoster[pk] != null ? _best(_byPoster[pk]!, h.year) : null;
    final titles = [h.title, h.originalTitle].map(norm).where((t) => t.isNotEmpty).toList();
    for (final t in titles) {
      if (hit != null) break;
      if (_byTitle[t] != null) hit = _best(_byTitle[t]!, h.year);
    }
    for (final t in titles) {
      if (hit != null || h.year.isEmpty) break;
      if (t.length < 6) continue;
      final cands = _withPrefix('$t ').where((o) => _itemYear(o) == h.year).toList();
      hit = _best(cands, h.year);
    }
    return hit;
  }
}

/// Só os destaques que a playlist tem (roda num isolate: listas grandes).
List<MatchedHighlight> matchHighlights(
  List<Highlight> highlights,
  List<VodItem> movies,
  List<VodItem> series,
) {
  final m = PlaylistMatcher(movies), s = PlaylistMatcher(series);
  return [
    for (final h in highlights)
      if ((h.isSeries ? s : m).match(h) case final VodItem item) MatchedHighlight(h, item),
  ];
}
