import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'core/di/injection.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(
      title: 'IPTV Player',
      size: Size(1440, 860),
      minimumSize: Size(1024, 640),
      center: true,
      backgroundColor: Color(0xFF05061B),
    ),
    () async {
      await windowManager.show();
      await windowManager.focus();
    },
  );

  await configureDependencies();
  runApp(const IptvApp());
}
