import '../../../../core/utils/result.dart';
import '../entities/account_info.dart';
import '../entities/playlist_account.dart';

abstract interface class AccountRepository {
  Future<Result<List<PlaylistAccount>>> getAccounts();

  /// Persiste e devolve a conta salva (o id pode mudar, ex.: id do backend).
  Future<Result<PlaylistAccount>> saveAccount(PlaylistAccount account);
  Future<Result<void>> removeAccount(String id);
  Future<Result<PlaylistAccount?>> getSelectedAccount();
  Future<Result<void>> selectAccount(String id);

  /// Valida credenciais no servidor (Xtream) e retorna dados da assinatura.
  Future<Result<AccountInfo>> validate(PlaylistAccount account);
}
