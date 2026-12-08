import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:media_kit/media_kit.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'core/di/injection.dart';
import 'core/theme/app_colors.dart';
import 'core/utils/platform.dart';
import 'features/account/data/datasources/account_local_datasource.dart';
import 'features/account/data/datasources/tv_account_seed.dart';
import 'features/catalog/domain/services/bundled_logos.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  if (isDesktop) {
    await windowManager.ensureInitialized();
    await windowManager.waitUntilReadyToShow(
      WindowOptions(
        title: 'Lume IPTV',
        size: const Size(1440, 860),
        minimumSize: const Size(1024, 640),
        center: true,
        backgroundColor: AppColors.ink,
        // Mac e Windows desenham a própria barra (DesktopWindowFrame).
        titleBarStyle: Platform.isMacOS || Platform.isWindows ? TitleBarStyle.hidden : TitleBarStyle.normal,
      ),
      () async {
        await windowManager.show();
        await windowManager.focus();
      },
    );
  }

  await configureDependencies();
  await seedTvAccount(getIt(), getIt<AccountLocalDataSource>());
  await seedTvTmdbKey(getIt());
  await BundledLogos.load();
  runApp(const IptvApp());
}
