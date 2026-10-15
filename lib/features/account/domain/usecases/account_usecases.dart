import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/result.dart';
import '../entities/account_info.dart';
import '../entities/playlist_account.dart';
import '../repositories/account_repository.dart';
import '../services/xtream_url_detector.dart';

class GetAccounts implements UseCase<List<PlaylistAccount>, NoParams> {
  const GetAccounts(this._repo);

  final AccountRepository _repo;

  @override
  Future<Result<List<PlaylistAccount>>> call(NoParams params) =>
      _repo.getAccounts();
}

class GetSelectedAccount implements UseCase<PlaylistAccount?, NoParams> {
  const GetSelectedAccount(this._repo);

  final AccountRepository _repo;

  @override
  Future<Result<PlaylistAccount?>> call(NoParams params) =>
      _repo.getSelectedAccount();
}

class SelectAccount implements UseCase<void, String> {
  const SelectAccount(this._repo);

  final AccountRepository _repo;

  @override
  Future<Result<void>> call(String id) => _repo.selectAccount(id);
}

class RemoveAccount implements UseCase<void, String> {
  const RemoveAccount(this._repo);

  final AccountRepository _repo;

  @override
  Future<Result<void>> call(String id) => _repo.removeAccount(id);
}

class ValidateAccount implements UseCase<AccountInfo, PlaylistAccount> {
  const ValidateAccount(this._repo);

  final AccountRepository _repo;

  @override
  Future<Result<AccountInfo>> call(PlaylistAccount account) =>
      _repo.validate(account);
}

/// Adiciona uma playlist. URLs M3U de servidores Xtream são convertidas para
/// conta Xtream (habilita EPG, catch-up e detalhes). Contas Xtream são
/// validadas antes de salvar. A nova conta passa a ser a selecionada.
class AddAccount implements UseCase<PlaylistAccount, PlaylistAccount> {
  const AddAccount(this._repo);

  final AccountRepository _repo;

  @override
  Future<Result<PlaylistAccount>> call(PlaylistAccount input) async {
    var account = _normalize(input);
    if (account.type == PlaylistType.m3u) {
      final creds = XtreamUrlDetector.detect(account.url);
      if (creds != null) {
        account = PlaylistAccount(
          id: account.id,
          name: account.name,
          type: PlaylistType.xtream,
          url: creds.host,
          username: creds.username,
          password: creds.password,
        );
      }
    }

    if (account.isXtream) {
      final validation = await _repo.validate(account);
      if (validation case Error(:final failure)) return Error(failure);
    }

    final saved = await _repo.saveAccount(account);
    if (saved case Success(:final value)) {
      await _repo.selectAccount(value.id);
    }
    return saved;
  }

  PlaylistAccount _normalize(PlaylistAccount a) {
    var url = a.url.trim();
    if (!url.startsWith(RegExp('https?://'))) url = 'http://$url';
    if (a.isXtream) url = url.replaceAll(RegExp(r'/+$'), '');
    return PlaylistAccount(
      id: a.id,
      name: a.name.trim().isEmpty ? Uri.parse(url).host : a.name.trim(),
      type: a.type,
      url: url,
      username: a.username.trim(),
      password: a.password.trim(),
    );
  }
}
