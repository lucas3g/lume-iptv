/// Nome de canal → chaves para casar com o guia de fora e com as logos do
/// pacote. Porta de `canal()`/`chaves()` do launcher da TV (`iptv-core.js`).
///
/// "Globo RBS TV Porto Alegre FHD²" → GLOBORBSPORTOALEGRE; as chaves são as
/// palavras coladas, da mais longa para a mais curta. [loose] (logos): vale
/// qualquer começo do nome. Guia: só a rede nacional de uma afiliada (a grade
/// da Globo serve à RBS; a do SporTV não serve ao SporTV 4).
abstract final class ChannelKeys {
  static final _strip = RegExp(
    r'^(FHD|UHD|HD|SD|4K|H265|HEVC|ALT|BKP|FPS|LEG|DUB|BR|BRASIL|BRAZIL|TV|CHANNEL|CANAL|ABERTA)$',
  );
  static const _networks = {'GLOBO', 'SBT', 'RECORD', 'BAND', 'REDETV'};
  static final _notNetwork = RegExp(r'^(NEWS|NOVELAS|HUMOR|TVZYN|SPORTS|PLAY|KIDS)$');

  /// Logo pela primeira palavra só para marca conhecida ("Series The Flash"
  /// não vira o canal "Series").
  static final _brands = RegExp(
    r'^(GLOBO|SBT|RECORD|BAND|REDETV|DISCOVERY|DISNEY|ESPN|SPORTV|HBO|TELECINE|PREMIERE|NBA|NFL|PARAMOUNT|CNN|FOX|TNT|WARNER|UNIVERSAL|NICKELODEON|CARTOON|CARTOONITO|GLOOB|COMBATE|MEGAPIX|AXN|SONY|HISTORY|AMC|TLC|MULTISHOW|GNT|VIVA|NBC|CBS|ABC)$',
  );

  static const _accents = {
    'Á': 'A', 'À': 'A', 'Â': 'A', 'Ã': 'A', 'Ä': 'A', 'É': 'E', 'È': 'E', 'Ê': 'E', 'Ë': 'E',
    'Í': 'I', 'Ì': 'I', 'Î': 'I', 'Ï': 'I', 'Ó': 'O', 'Ò': 'O', 'Ô': 'O', 'Õ': 'O', 'Ö': 'O',
    'Ú': 'U', 'Ù': 'U', 'Û': 'U', 'Ü': 'U', 'Ç': 'C', 'Ñ': 'N',
  };

  static String _foldAccents(String s) {
    final b = StringBuffer();
    for (final ch in s.split('')) {
      b.write(_accents[ch] ?? ch);
    }
    return b.toString();
  }

  /// Palavras significativas do nome, em maiúsculas e sem acento.
  static List<String> words(String? name) {
    var n = _foldAccents((name ?? '').toUpperCase())
        .replaceAll('&AMP;', '&')
        .replaceFirst(RegExp(r'^SAO PAULO/SP\s+'), '')
        .replaceAll(RegExp(r'\[[^\]]*\]|\([^)]*\)'), ' ')
        .replaceAll('INTERNACIONAL', 'INTERNATIONAL')
        .replaceAll(RegExp(r'\bREDE ?TV\b'), 'REDETV')
        .replaceAll('&', '');
    return n
        .split(RegExp(r'[^A-Z0-9]+'))
        .where((w) => w.isNotEmpty && !_strip.hasMatch(w))
        .toList();
  }

  static List<String> of(String? name, {bool loose = false}) {
    final w = words(name);
    if (w.isEmpty) return const [];
    final out = <String>[w.join()];
    if (w.length > 1 && w.last == '1') out.add(w.sublist(0, w.length - 1).join());
    if (loose) {
      for (var i = w.length - 1; i >= 1; i--) {
        final k = w.sublist(0, i).join();
        if (k.length >= 3 && (i > 1 || _brands.hasMatch(w.first))) out.add(k);
      }
    } else if (w.length > 1 && _networks.contains(w.first) && !_notNetwork.hasMatch(w[1])) {
      out.add(w.first);
    }
    return out;
  }
}
