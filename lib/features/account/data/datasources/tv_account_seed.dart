import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/playlist_account.dart';
import 'account_local_datasource.dart';

/// Mesma linha Xtream que o launcher da TV usa (`funplay_playlist` em
/// lgtv/config.json). Entra uma vez só: se for apagada ou trocada nos
/// Ajustes, não volta.
const tvAccount = PlaylistAccount(
  id: 'tv-lg',
  name: 'Conta da TV',
  type: PlaylistType.xtream,
  url: 'http://estrelasolitaria.sbs',
  username: 'teste',
  password: 'teste',
);

const _seededKey = 'tv_account_seeded';

Future<void> seedTvAccount(
  SharedPreferences prefs,
  AccountLocalDataSource local,
) async {
  if (prefs.getBool(_seededKey) ?? false) return;
  final list = local.getAccounts()..removeWhere((a) => a.id == tvAccount.id);
  await local.saveAccounts([tvAccount, ...list]);
  await local.setSelectedId(tvAccount.id);
  await prefs.setBool(_seededKey, true);
}

/// Chave do TMDB da TV, passada no build com
/// `--dart-define=TMDB_KEY=...` (fica fora do código). Só preenche se
/// Ajustes › Destaques estiver vazio.
Future<void> seedTvTmdbKey(SharedPreferences prefs) async {
  const key = String.fromEnvironment('TMDB_KEY');
  if (key.isEmpty || (prefs.getString('tmdb_key') ?? '').isNotEmpty) return;
  await prefs.setString('tmdb_key', key);
}
