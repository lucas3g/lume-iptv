import '../services/funplay_protocol.dart';

class FunPlayIdentity {
  const FunPlayIdentity({
    required this.deviceId,
    required this.mac,
    this.token,
  });

  final String deviceId;
  final String mac;
  final String? token;
}

abstract interface class FunPlayLocalDataSource {
  FunPlayIdentity load();
  Future<void> save(FunPlayIdentity identity);
}

abstract interface class FunPlayRemoteDataSource {
  Future<FunPlayRegistration> register({required String mac});
  Future<List<Map<String, dynamic>>> playlists(String token);
}
