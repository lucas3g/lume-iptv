import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/theme/app_theme.dart';
import 'features/home/presentation/pages/home_page.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

class IptvApp extends StatelessWidget {
  const IptvApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IPTV Player',
      debugShowCheckedModeBanner: false,
      navigatorKey: rootNavigatorKey,
      theme: AppTheme.dark,
      darkTheme: AppTheme.dark,
      themeMode: ThemeMode.dark,
      // Esc / Backspace do controle voltam uma tela, como o "back" do original.
      shortcuts: {
        ...WidgetsApp.defaultShortcuts,
        const SingleActivator(LogicalKeyboardKey.escape): const _BackIntent(),
        const SingleActivator(LogicalKeyboardKey.goBack): const _BackIntent(),
      },
      actions: {
        ...WidgetsApp.defaultActions,
        _BackIntent: CallbackAction<_BackIntent>(
          onInvoke: (_) => rootNavigatorKey.currentState?.maybePop(),
        ),
      },
      home: const HomePage(),
    );
  }
}

class _BackIntent extends Intent {
  const _BackIntent();
}
