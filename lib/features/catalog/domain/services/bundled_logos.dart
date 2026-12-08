import 'dart:convert';

import 'package:flutter/services.dart';

import 'channel_keys.dart';

/// Logos de reserva que vão no pacote (geradas do catálogo iptv-org pelo
/// `ferramentas/gerar-logos.js` do launcher da TV). Usadas quando o painel
/// não manda logo ou ela não carrega.
class BundledLogos {
  BundledLogos._(this._byKey);

  static BundledLogos _instance = BundledLogos._(const {});
  static BundledLogos get instance => _instance;

  final Map<String, String> _byKey;

  static Future<void> load([AssetBundle? bundle]) async {
    try {
      final raw = await (bundle ?? rootBundle).loadString('assets/logos/index.json');
      final map = (jsonDecode(raw) as Map<String, dynamic>).cast<String, String>();
      _instance = BundledLogos._(map);
    } catch (_) {
      // Sem índice: só as logos do painel.
    }
  }

  /// Caminho do asset para o canal [name], ou nulo.
  String? assetFor(String name) {
    for (final k in ChannelKeys.of(name, loose: true)) {
      final file = _byKey[k];
      if (file != null) return 'assets/logos/$file';
    }
    return null;
  }
}
