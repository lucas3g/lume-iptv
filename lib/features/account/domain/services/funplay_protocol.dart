import 'dart:math';

import '../entities/playlist_account.dart';
import 'xtream_url_detector.dart';

/// Sessão devolvida por `POST /api/register_device`.
class FunPlayRegistration {
  const FunPlayRegistration({
    required this.token,
    required this.playlists,
    this.deviceId,
    this.payed = false,
  });

  final String token;
  final String? deviceId;
  final bool payed;
  final List<Map<String, dynamic>> playlists;
}

/// Regras observadas no cliente Fun Play 1.1.0 (`bundle.js`).
///
/// O shell registra o aparelho e recebe token + playlists. Cada playlist
/// traz uma URL M3U; se for Xtream (`get.php`, `/playlist/` ou `/m3u-ts/`),
/// o player passa a falar `player_api.php` com essas credenciais.
abstract final class FunPlayProtocol {
  static const appVersion = '1.1.0';
  static const appName = 'fun-plus-play';

  static const apiHosts = [
    'https://api.funplays.app',
    'https://api.funplays.vip',
    'https://api.funplays.org',
  ];

  static const _alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';

  static String newDeviceId([Random? random]) {
    final rng = random ?? Random.secure();
    return String.fromCharCodes(
      List.generate(
        16,
        (_) => _alphabet.codeUnitAt(rng.nextInt(_alphabet.length)),
      ),
    );
  }

  /// `aa:bb:cc:dd:ee:ff` a partir dos 12 primeiros caracteres alfanuméricos,
  /// como `getMacAndDeviceId` faz no Android.
  static String macFromDeviceId(String deviceId) {
    var id = deviceId
        .replaceAll(RegExp(r'[^a-z0-9]', caseSensitive: false), '')
        .toLowerCase();
    if (id.length < 12) id = id.padRight(12, '0');
    return [for (var i = 0; i < 6; i++) id.substring(i * 2, i * 2 + 2)]
        .join(':');
  }

  /// MAC colado pelo usuário: 6 pares, 12 caracteres ou Android ID de 16.
  ///
  /// Chave curta do aparelho não vira MAC. Completar com zero criaria outra
  /// conta de teste vazia.
  static String? tryParseMac(String raw) {
    final trimmed = raw.trim().toLowerCase();
    if (RegExp(r'^([0-9a-z]{2}:){5}[0-9a-z]{2}$').hasMatch(trimmed)) {
      return trimmed;
    }
    final id = trimmed.replaceAll(RegExp(r'[^a-z0-9]'), '');
    if (id.length == 12 || id.length == 16) return macFromDeviceId(id);
    return null;
  }

  /// Aceita MAC já formatado ou um id cru (Android ID).
  static String normalizeMac(String raw) {
    return tryParseMac(raw) ?? macFromDeviceId(raw);
  }

  static FunPlayRegistration parseRegistration(dynamic json) {
    if (json is! Map)
      throw const FormatException('Resposta Fun Play sem objeto');
    final body = json.cast<String, dynamic>();
    final failed =
        body['error'] == true || body['error'] == 1 || body['error'] == 'true';
    if (failed) {
      final message = body['message'];
      final text = message is String && message.isNotEmpty
          ? message
          : 'Fun Play recusou o aparelho (${body['status'] ?? body['code'] ?? 'erro'})';
      throw FunPlayApiException(text, blocked: '${body['code']}' == '402');
    }
    final message = body['message'];
    if (message is! Map)
      throw const FormatException('Resposta Fun Play sem message');
    final payload = message.cast<String, dynamic>();
    final token = payload['token'];
    if (token is! String || token.isEmpty) {
      throw const FormatException('Fun Play não devolveu token');
    }
    final device = payload['device'];
    final deviceId = device is Map ? device['id']?.toString() : null;
    final payed = device is Map && device['payed'] == true;
    return FunPlayRegistration(
      token: token,
      deviceId: deviceId,
      payed: payed,
      playlists: _playlistMaps(payload['playlists']),
    );
  }

  static List<Map<String, dynamic>> parsePlaylistList(dynamic json) {
    if (json is! Map) return const [];
    final body = json.cast<String, dynamic>();
    final message = body['message'];
    if (message is List) return _playlistMaps(message);
    if (message is Map && message['playlists'] is List) {
      return _playlistMaps(message['playlists']);
    }
    return _playlistMaps(body['playlists']);
  }

  static List<Map<String, dynamic>> _playlistMaps(dynamic raw) {
    if (raw is! List) return const [];
    return [
      for (final item in raw)
        if (item is Map) item.cast<String, dynamic>(),
    ];
  }

  /// Converte uma playlist da nuvem na conta local. `null` se não houver URL.
  static PlaylistAccount? toAccount(Map<String, dynamic> json) {
    final url =
        _string(json['url']) ??
        _string(json['playlist_url']) ??
        _string(json['link']);
    if (url == null) return null;
    final remoteId =
        _string(json['id']) ?? url.hashCode.toUnsigned(32).toRadixString(16);
    final name = _string(json['name']);
    final creds = XtreamUrlDetector.detect(url);
    if (creds != null) {
      return PlaylistAccount(
        id: 'fp-$remoteId',
        name: name ?? creds.username,
        type: PlaylistType.xtream,
        url: creds.host,
        username: creds.username,
        password: creds.password,
      );
    }
    return PlaylistAccount(
      id: 'fp-$remoteId',
      name: name ?? url,
      type: PlaylistType.m3u,
      url: url,
    );
  }

  static String? _string(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }
}

class FunPlayApiException implements Exception {
  const FunPlayApiException(this.message, {this.blocked = false});

  final String message;
  final bool blocked;

  @override
  String toString() => message;
}
