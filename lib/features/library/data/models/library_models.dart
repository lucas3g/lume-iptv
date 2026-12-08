import '../../../catalog/domain/entities/content_type.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/entities/watch_progress.dart';

abstract final class WatchProgressModel {
  static WatchProgress fromJson(Map<String, dynamic> j) => WatchProgress(
        key: j['key'] as String,
        type: ContentType.values.byName(j['type'] as String),
        itemId: j['itemId'] as String,
        title: j['title'] as String? ?? '',
        poster: j['poster'] as String?,
        position: Duration(milliseconds: j['position'] as int? ?? 0),
        duration: Duration(milliseconds: j['duration'] as int? ?? 0),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(j['updatedAt'] as int? ?? 0),
        season: j['season'] as int?,
        episode: j['episode'] as int?,
      );

  static Map<String, dynamic> toJson(WatchProgress p) => {
        'key': p.key,
        'type': p.type.name,
        'itemId': p.itemId,
        'title': p.title,
        'poster': p.poster,
        'position': p.position.inMilliseconds,
        'duration': p.duration.inMilliseconds,
        'updatedAt': p.updatedAt.millisecondsSinceEpoch,
        'season': p.season,
        'episode': p.episode,
      };
}

abstract final class AppSettingsModel {
  static AppSettings fromJson(
    Map<String, dynamic> j, {
    StreamFormat defaultFormat = StreamFormat.ts,
  }) =>
      AppSettings(
        streamFormat: StreamFormat.values.asNameMap()[j['streamFormat']] ?? defaultFormat,
        pinCode: j['pinCode'] as String? ?? '0000',
      );

  static Map<String, dynamic> toJson(AppSettings s) => {
        'streamFormat': s.streamFormat.name,
        'pinCode': s.pinCode,
      };
}

abstract final class CategoryPrefsModel {
  static Set<String> _set(dynamic v) => v is List ? v.cast<String>().toSet() : <String>{};

  static CategoryPrefs fromJson(Map<String, dynamic> j) => CategoryPrefs(
        hidden: _set(j['hidden']),
        locked: _set(j['locked']),
        unlockedAdult: _set(j['unlockedAdult']),
      );

  static Map<String, dynamic> toJson(CategoryPrefs p) => {
        'hidden': p.hidden.toList(),
        'locked': p.locked.toList(),
        'unlockedAdult': p.unlockedAdult.toList(),
      };
}
