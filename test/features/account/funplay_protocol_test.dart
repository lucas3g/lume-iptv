import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/account/domain/entities/playlist_account.dart';
import 'package:iptv_player/features/account/domain/services/funplay_protocol.dart';

void main() {
  test('formata MAC com os 12 primeiros caracteres do id', () {
    expect(
      FunPlayProtocol.macFromDeviceId('aabbccddeeff9999'),
      'aa:bb:cc:dd:ee:ff',
    );
    expect(
      FunPlayProtocol.normalizeMac('AA:BB:CC:DD:EE:FF'),
      'aa:bb:cc:dd:ee:ff',
    );
    expect(
      FunPlayProtocol.tryParseMac('9j:z8:hk:9f:1i:fs'),
      '9j:z8:hk:9f:1i:fs',
    );
    expect(FunPlayProtocol.tryParseMac('558245'), isNull);
    expect(FunPlayProtocol.tryParseMac(''), isNull);
  });

  test('lê token e playlists de register_device', () {
    final session = FunPlayProtocol.parseRegistration({
      'error': false,
      'message': {
        'token': 'tok-1',
        'device': {'id': 'dev-9', 'payed': true},
        'playlists': [
          {
            'id': 7,
            'name': 'Casa',
            'url': 'http://srv.example:8080/get.php?username=ana&password=segredo&type=m3u_plus&output=ts',
          },
          {
            'id': 'm3u-1',
            'name': 'Rádio',
            'url': 'https://example.com/lista.m3u',
          },
        ],
      },
    });

    expect(session.token, 'tok-1');
    expect(session.deviceId, 'dev-9');
    expect(session.payed, isTrue);
    final accounts = session.playlists.map(FunPlayProtocol.toAccount).toList();
    expect(accounts[0], isA<PlaylistAccount>());
    expect(accounts[0]!.type, PlaylistType.xtream);
    expect(accounts[0]!.id, 'fp-7');
    expect(accounts[0]!.url, 'http://srv.example:8080');
    expect(accounts[0]!.username, 'ana');
    expect(accounts[0]!.password, 'segredo');
    expect(accounts[1]!.type, PlaylistType.m3u);
    expect(accounts[1]!.url, 'https://example.com/lista.m3u');
  });

  test('trata dispositivo bloqueado', () {
    expect(
      () => FunPlayProtocol.parseRegistration({
        'error': true,
        'code': 402,
        'message': 'Your device is blocked',
      }),
      throwsA(
        isA<FunPlayApiException>().having((e) => e.blocked, 'blocked', true),
      ),
    );
  });
}
