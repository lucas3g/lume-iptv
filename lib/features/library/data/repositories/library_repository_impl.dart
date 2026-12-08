import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../catalog/domain/entities/content_type.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/watch_progress.dart';
import '../../domain/repositories/library_repository.dart';
import '../models/library_models.dart';

/// Persistência em SharedPreferences, com chaves por conta
/// (equivalente ao `playlistData-{id}` do app original).
class LibraryRepositoryImpl implements LibraryRepository {
  LibraryRepositoryImpl(this._prefs);

  final SharedPreferences _prefs;

  String _favKey(String acc, ContentType t) => 'fav:$acc:${t.name}';
  String _progressKey(String acc) => 'progress:$acc';
  String _catKey(String acc) => 'categories:$acc';
  static const _settingsKey = 'settings';

  Map<String, dynamic> _readMap(String key) {
    final raw = _prefs.getString(key);
    if (raw == null) return {};
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  @override
  Set<String> getFavorites(String accountId, ContentType type) =>
      (_prefs.getStringList(_favKey(accountId, type)) ?? const []).toSet();

  @override
  Future<bool> toggleFavorite(String accountId, ContentType type, String id) async {
    final favs = getFavorites(accountId, type);
    final added = favs.add(id);
    if (!added) favs.remove(id);
    await _prefs.setStringList(_favKey(accountId, type), favs.toList());
    return added;
  }

  @override
  List<WatchProgress> getAllProgress(String accountId) => _readMap(_progressKey(accountId))
      .values
      .whereType<Map<String, dynamic>>()
      .map(WatchProgressModel.fromJson)
      .toList();

  @override
  WatchProgress? getProgress(String accountId, String key) {
    final raw = _readMap(_progressKey(accountId))[key];
    return raw is Map<String, dynamic> ? WatchProgressModel.fromJson(raw) : null;
  }

  @override
  Future<void> saveProgress(String accountId, WatchProgress progress) async {
    final map = _readMap(_progressKey(accountId));
    map[progress.key] = WatchProgressModel.toJson(progress);
    await _prefs.setString(_progressKey(accountId), jsonEncode(map));
  }

  @override
  CategoryPrefs getCategoryPrefs(String accountId) =>
      CategoryPrefsModel.fromJson(_readMap(_catKey(accountId)));

  @override
  Future<void> saveCategoryPrefs(String accountId, CategoryPrefs prefs) =>
      _prefs.setString(_catKey(accountId), jsonEncode(CategoryPrefsModel.toJson(prefs)));

  @override
  // iPhone: HLS por padrão, que o AVPlayer toca (e manda por AirPlay); o
  // MPEG-TS cru só abre no media_kit.
  AppSettings getSettings() => AppSettingsModel.fromJson(
        _readMap(_settingsKey),
        defaultFormat: Platform.isIOS ? StreamFormat.m3u8 : StreamFormat.ts,
      );

  @override
  Future<void> saveSettings(AppSettings settings) =>
      _prefs.setString(_settingsKey, jsonEncode(AppSettingsModel.toJson(settings)));

  @override
  Future<void> clearAccountData(
    String accountId, {
    bool favorites = true,
    bool progress = true,
  }) async {
    if (favorites) {
      for (final t in ContentType.values) {
        await _prefs.remove(_favKey(accountId, t));
      }
    }
    if (progress) await _prefs.remove(_progressKey(accountId));
  }
}
