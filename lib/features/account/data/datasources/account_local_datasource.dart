import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/entities/playlist_account.dart';
import '../models/playlist_account_model.dart';

abstract interface class AccountLocalDataSource {
  List<PlaylistAccount> getAccounts();
  Future<void> saveAccounts(List<PlaylistAccount> accounts);
  String? getSelectedId();
  Future<void> setSelectedId(String? id);
}

class AccountLocalDataSourceImpl implements AccountLocalDataSource {
  AccountLocalDataSourceImpl(this._prefs);

  final SharedPreferences _prefs;

  static const _accountsKey = 'accounts';
  static const _selectedKey = 'selected_account';

  @override
  List<PlaylistAccount> getAccounts() {
    final raw = _prefs.getString(_accountsKey);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .cast<Map<String, dynamic>>()
        .map(PlaylistAccountModel.fromJson)
        .toList();
  }

  @override
  Future<void> saveAccounts(List<PlaylistAccount> accounts) => _prefs.setString(
    _accountsKey,
    jsonEncode(accounts.map(PlaylistAccountModel.toJson).toList()),
  );

  @override
  String? getSelectedId() => _prefs.getString(_selectedKey);

  @override
  Future<void> setSelectedId(String? id) async {
    if (id == null) {
      await _prefs.remove(_selectedKey);
    } else {
      await _prefs.setString(_selectedKey, id);
    }
  }
}
