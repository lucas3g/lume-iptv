import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/error/exceptions.dart';
import '../../../../core/network/http_client.dart';
import '../../domain/repositories/funplay_gateway.dart';
import '../../domain/services/funplay_protocol.dart';

class FunPlayLocalDataSourceImpl implements FunPlayLocalDataSource {
  FunPlayLocalDataSourceImpl(this._prefs);

  final SharedPreferences _prefs;

  static const _deviceId = 'funplay_device_id';
  static const _mac = 'funplay_mac';
  static const _token = 'funplay_token';

  @override
  FunPlayIdentity load() {
    final deviceId =
        _prefs.getString(_deviceId) ?? FunPlayProtocol.newDeviceId();
    if (_prefs.getString(_deviceId) == null) {
      _prefs.setString(_deviceId, deviceId);
    }
    final storedMac = _prefs.getString(_mac);
    return FunPlayIdentity(
      deviceId: deviceId,
      mac: storedMac == null || storedMac.isEmpty ? '' : storedMac,
      token: _prefs.getString(_token),
    );
  }

  @override
  Future<void> save(FunPlayIdentity identity) async {
    await _prefs.setString(_deviceId, identity.deviceId);
    if (identity.mac.isEmpty) {
      await _prefs.remove(_mac);
    } else {
      await _prefs.setString(_mac, identity.mac);
    }
    final token = identity.token;
    if (token == null || token.isEmpty) {
      await _prefs.remove(_token);
    } else {
      await _prefs.setString(_token, token);
    }
  }
}

class FunPlayRemoteDataSourceImpl implements FunPlayRemoteDataSource {
  FunPlayRemoteDataSourceImpl(this._http);

  final HttpClient _http;

  @override
  Future<FunPlayRegistration> register({required String mac}) {
    return _withFallback((host) async {
      final json = await _http.sendJson(
        'POST',
        Uri.parse('$host/api/register_device'),
        body: {
          'mac': mac,
          // O painel responde 500 para outros valores. O cliente Android manda isto.
          'model': 'android',
          'os_version': Platform.operatingSystem,
          'app_version': FunPlayProtocol.appVersion,
        },
      );
      return FunPlayProtocol.parseRegistration(json);
    });
  }

  @override
  Future<List<Map<String, dynamic>>> playlists(String token) {
    return _withFallback((host) async {
      final json = await _http.sendJson(
        'GET',
        Uri.parse('$host/api/playlist'),
        headers: {'Authorization': token},
      );
      return FunPlayProtocol.parsePlaylistList(json);
    });
  }

  Future<T> _withFallback<T>(Future<T> Function(String host) call) async {
    Object? last;
    for (final host in FunPlayProtocol.apiHosts) {
      try {
        return await call(host);
      } on FunPlayApiException {
        rethrow;
      } on AuthException {
        rethrow;
      } catch (e) {
        last = e;
      }
    }
    if (last is Exception) throw last;
    throw const NetworkException('Fun Play indisponível');
  }
}
