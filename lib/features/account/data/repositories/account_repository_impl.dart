import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/result.dart';
import '../../domain/entities/account_info.dart';
import '../../domain/entities/playlist_account.dart';
import '../../domain/repositories/account_repository.dart';
import '../datasources/account_local_datasource.dart';
import '../datasources/account_remote_datasource.dart';

class AccountRepositoryImpl implements AccountRepository {
  AccountRepositoryImpl(this._local, this._remote);

  final AccountLocalDataSource _local;
  final AccountRemoteDataSource _remote;

  @override
  Future<Result<List<PlaylistAccount>>> getAccounts() async {
    try {
      return Success(_local.getAccounts());
    } catch (_) {
      return const Error(CacheFailure());
    }
  }

  @override
  Future<Result<PlaylistAccount>> saveAccount(PlaylistAccount account) async {
    try {
      final list = _local.getAccounts()..removeWhere((a) => a.id == account.id);
      await _local.saveAccounts([...list, account]);
      return Success(account);
    } catch (_) {
      return const Error(CacheFailure());
    }
  }

  @override
  Future<Result<void>> removeAccount(String id) async {
    try {
      final list = _local.getAccounts()..removeWhere((a) => a.id == id);
      await _local.saveAccounts(list);
      if (_local.getSelectedId() == id) {
        await _local.setSelectedId(list.isEmpty ? null : list.first.id);
      }
      return const Success(null);
    } catch (_) {
      return const Error(CacheFailure());
    }
  }

  @override
  Future<Result<PlaylistAccount?>> getSelectedAccount() async {
    try {
      final id = _local.getSelectedId();
      final list = _local.getAccounts();
      if (list.isEmpty) return const Success(null);
      return Success(
        list.firstWhere((a) => a.id == id, orElse: () => list.first),
      );
    } catch (_) {
      return const Error(CacheFailure());
    }
  }

  @override
  Future<Result<void>> selectAccount(String id) async {
    await _local.setSelectedId(id);
    return const Success(null);
  }

  @override
  Future<Result<AccountInfo>> validate(PlaylistAccount account) async {
    if (!account.isXtream) return const Success(AccountInfo(status: 'Active'));
    try {
      return Success(await _remote.authenticate(account));
    } on AuthException {
      return const Error(AuthFailure());
    } on NetworkException catch (e) {
      return Error(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Error(ServerFailure(e.message, statusCode: e.statusCode));
    } on ParseException {
      return const Error(
        ParseFailure('O servidor não respondeu como Xtream Codes'),
      );
    }
  }
}
