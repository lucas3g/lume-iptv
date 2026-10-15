import 'package:flutter_test/flutter_test.dart';
import 'package:iptv_player/features/catalog/domain/entities/category.dart';
import 'package:iptv_player/features/catalog/domain/entities/content_type.dart';
import 'package:iptv_player/features/library/data/repositories/library_repository_impl.dart';
import 'package:iptv_player/features/library/domain/entities/app_settings.dart';
import 'package:iptv_player/features/library/domain/entities/watch_progress.dart';
import 'package:iptv_player/features/library/domain/usecases/library_usecases.dart';
import 'package:shared_preferences/shared_preferences.dart';

WatchProgress _p(String key, String itemId, int pos, int dur, int at, {ContentType? type}) =>
    WatchProgress(
      key: key,
      type: type ?? ContentType.series,
      itemId: itemId,
      title: key,
      position: Duration(seconds: pos),
      duration: Duration(seconds: dur),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(at),
    );

void main() {
  late LibraryRepositoryImpl repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    repo = LibraryRepositoryImpl(await SharedPreferences.getInstance());
  });

  test('mantém só o episódio mais recente por série e remove concluídos', () async {
    await repo.saveProgress('acc', _p('series:s1:1:1', 's1', 100, 1000, 1));
    await repo.saveProgress('acc', _p('series:s1:1:2', 's1', 300, 1000, 2));
    await repo.saveProgress('acc', _p('series:s2:1:1', 's2', 995, 1000, 3)); // concluído
    await repo.saveProgress('acc', _p('movie:m1', 'm1', 10, 100, 4, type: ContentType.movie));

    final list = GetContinueWatching(repo)('acc', ContentType.series);
    expect(list.map((p) => p.key), ['series:s1:1:2']);
  });

  test('favoritos alternam por conta e tipo', () async {
    final toggle = ToggleFavorite(repo);
    expect(await toggle('acc', ContentType.live, '1'), isTrue);
    expect(repo.getFavorites('acc', ContentType.live), {'1'});
    expect(repo.getFavorites('outra', ContentType.live), isEmpty);
    expect(await toggle('acc', ContentType.live, '1'), isFalse);
    expect(repo.getFavorites('acc', ContentType.live), isEmpty);
  });

  test('categoria adulta vem bloqueada até ser liberada', () {
    const isLocked = IsCategoryLocked();
    const adult = Category(id: '9', name: 'XXX Adultos');
    const normal = Category(id: '1', name: 'Esportes');
    expect(isLocked(const CategoryPrefs(), ContentType.live, adult), isTrue);
    expect(isLocked(const CategoryPrefs(), ContentType.live, normal), isFalse);
    expect(
      isLocked(const CategoryPrefs(unlockedAdult: {'live:9'}), ContentType.live, adult),
      isFalse,
    );
    expect(isLocked(const CategoryPrefs(locked: {'live:1'}), ContentType.live, normal), isTrue);
  });
}
