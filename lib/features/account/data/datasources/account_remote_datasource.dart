import '../../../../core/error/exceptions.dart';
import '../../../../core/network/http_client.dart';
import '../../domain/entities/account_info.dart';
import '../../domain/entities/playlist_account.dart';
import '../models/account_info_model.dart';

abstract interface class AccountRemoteDataSource {
  Future<AccountInfo> authenticate(PlaylistAccount account);
}

class AccountRemoteDataSourceImpl implements AccountRemoteDataSource {
  AccountRemoteDataSourceImpl(this._http);

  final HttpClient _http;

  /// Mesmas regras do `checkUserAccount` original: auth == 0 → credencial
  /// inválida; status diferente de Active ou exp_date vencido → erro.
  @override
  Future<AccountInfo> authenticate(PlaylistAccount account) async {
    final uri = Uri.parse('${account.url}/player_api.php').replace(
      queryParameters: {
        'username': account.username,
        'password': account.password,
      },
    );
    final userInfo = AccountInfoModel.userInfoOrThrow(await _http.getJson(uri));
    if ('${userInfo['auth']}' == '0') throw const AuthException();

    final info = AccountInfoModel.fromXtream(userInfo);
    final expired = info.expiresAt?.isBefore(DateTime.now()) ?? false;
    if (!info.isActive || expired) {
      throw ServerException(
        expired ? 'Assinatura expirada' : 'Conta ${info.status}',
      );
    }
    return info;
  }
}
