import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/result.dart';
import '../repositories/funplay_gateway.dart';
import '../services/funplay_protocol.dart';
import 'account_usecases.dart';

/// Resultado de um registro em `/api/register_device`.
class FunPlaySyncOutcome {
  const FunPlaySyncOutcome({required this.imported, required this.payed});

  final int imported;
  final bool payed;
}

/// Registra o aparelho na API Fun Play e importa as playlists da conta.
class SyncFunPlay {
  const SyncFunPlay(this._local, this._remote, this._addAccount);

  final FunPlayLocalDataSource _local;
  final FunPlayRemoteDataSource _remote;
  final AddAccount _addAccount;

  /// [macOverride] é o MAC copiado do Fun Play no aparelho ativado.
  Future<Result<FunPlaySyncOutcome>> call(String? macOverride) async {
    final stored = _local.load();
    final typed = macOverride?.trim() ?? '';
    if (typed.isEmpty) {
      return const Error(
        ParseFailure(
          'Informe o MAC do aparelho em que a conta Fun Play foi ativada.',
        ),
      );
    }
    final mac = FunPlayProtocol.tryParseMac(typed);
    if (mac == null) {
      return const Error(
        ParseFailure(
          'MAC inválido. No Fun Play ele aparece como aa:bb:cc:dd:ee:ff, '
          'nas informações da conta. A chave numérica do aparelho não serve.',
        ),
      );
    }
    try {
      final registration = await _remote.register(mac: mac);
      var lists = registration.playlists;
      if (lists.isEmpty && registration.token.isNotEmpty) {
        lists = await _remote.playlists(registration.token);
      }
      final keep = lists.isNotEmpty || registration.payed;
      await _local.save(
        FunPlayIdentity(
          deviceId: stored.deviceId,
          mac: keep ? mac : '',
          token: keep ? registration.token : null,
        ),
      );

      var imported = 0;
      Failure? firstError;
      for (final raw in lists) {
        final account = FunPlayProtocol.toAccount(raw);
        if (account == null) continue;
        final saved = await _addAccount(account);
        switch (saved) {
          case Success():
            imported++;
          case Error(:final failure):
            firstError ??= failure;
        }
      }
      if (imported == 0 && firstError != null) return Error(firstError);
      return Success(
        FunPlaySyncOutcome(imported: imported, payed: registration.payed),
      );
    } on FunPlayApiException catch (e) {
      return Error(
        e.blocked ? AuthFailure(e.message) : ServerFailure(e.message),
      );
    } on AuthException catch (e) {
      return Error(AuthFailure(e.message));
    } on ServerException catch (e) {
      return Error(ServerFailure(e.message, statusCode: e.statusCode));
    } on NetworkException catch (e) {
      return Error(NetworkFailure(e.message));
    } on ParseException catch (e) {
      return Error(ParseFailure(e.message));
    } on FormatException catch (e) {
      return Error(ParseFailure(e.message));
    }
  }
}
