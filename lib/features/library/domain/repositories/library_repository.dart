import '../../../catalog/domain/entities/content_type.dart';
import '../entities/app_settings.dart';
import '../entities/watch_progress.dart';

/// Dados locais do usuário. Operações síncronas/rápidas sobre armazenamento
/// local, por isso sem Result: falhas aqui são bugs, não estados esperados.
abstract interface class LibraryRepository {
  Set<String> getFavorites(String accountId, ContentType type);
  Future<bool> toggleFavorite(String accountId, ContentType type, String id);

  WatchProgress? getProgress(String accountId, String key);
  List<WatchProgress> getAllProgress(String accountId);
  Future<void> saveProgress(String accountId, WatchProgress progress);

  CategoryPrefs getCategoryPrefs(String accountId);
  Future<void> saveCategoryPrefs(String accountId, CategoryPrefs prefs);

  AppSettings getSettings();
  Future<void> saveSettings(AppSettings settings);

  Future<void> clearAccountData(String accountId, {bool favorites, bool progress});
}
