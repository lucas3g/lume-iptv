import '../../../catalog/domain/entities/category.dart';
import '../../../catalog/domain/entities/content_type.dart';
import '../entities/app_settings.dart';
import '../entities/watch_progress.dart';
import '../repositories/library_repository.dart';

class ToggleFavorite {
  const ToggleFavorite(this._repo);

  final LibraryRepository _repo;

  Future<bool> call(String accountId, ContentType type, String id) =>
      _repo.toggleFavorite(accountId, type, id);
}

class GetFavorites {
  const GetFavorites(this._repo);

  final LibraryRepository _repo;

  Set<String> call(String accountId, ContentType type) => _repo.getFavorites(accountId, type);
}

class GetProgress {
  const GetProgress(this._repo);

  final LibraryRepository _repo;

  WatchProgress? call(String accountId, String key) => _repo.getProgress(accountId, key);
}

class SaveProgress {
  const SaveProgress(this._repo);

  final LibraryRepository _repo;

  Future<void> call(String accountId, WatchProgress progress) =>
      _repo.saveProgress(accountId, progress);
}

/// "Continuar assistindo": item mais recente por filme/série ainda não
/// concluído, ordenado do mais recente para o mais antigo.
class GetContinueWatching {
  const GetContinueWatching(this._repo);

  final LibraryRepository _repo;

  List<WatchProgress> call(String accountId, ContentType type) {
    final latest = <String, WatchProgress>{};
    for (final p in _repo.getAllProgress(accountId).where((p) => p.type == type)) {
      final current = latest[p.itemId];
      if (current == null || p.updatedAt.isAfter(current.updatedAt)) latest[p.itemId] = p;
    }
    return latest.values.where((p) => !p.isFinished).toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
  }
}

class GetSettings {
  const GetSettings(this._repo);

  final LibraryRepository _repo;

  AppSettings call() => _repo.getSettings();
}

class SaveSettings {
  const SaveSettings(this._repo);

  final LibraryRepository _repo;

  Future<void> call(AppSettings settings) => _repo.saveSettings(settings);
}

class GetCategoryPrefs {
  const GetCategoryPrefs(this._repo);

  final LibraryRepository _repo;

  CategoryPrefs call(String accountId) => _repo.getCategoryPrefs(accountId);
}

class SaveCategoryPrefs {
  const SaveCategoryPrefs(this._repo);

  final LibraryRepository _repo;

  Future<void> call(String accountId, CategoryPrefs prefs) =>
      _repo.saveCategoryPrefs(accountId, prefs);
}

/// Regra de bloqueio: categoria marcada manualmente ou adulta não liberada.
class IsCategoryLocked {
  const IsCategoryLocked();

  bool call(CategoryPrefs prefs, ContentType type, Category category) {
    final key = CategoryPrefs.keyOf(type, category.id);
    if (prefs.locked.contains(key)) return true;
    return category.looksAdult && !prefs.unlockedAdult.contains(key);
  }
}

class ClearAccountData {
  const ClearAccountData(this._repo);

  final LibraryRepository _repo;

  Future<void> call(String accountId, {bool favorites = true, bool progress = true}) =>
      _repo.clearAccountData(accountId, favorites: favorites, progress: progress);
}
