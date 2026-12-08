import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'core/theme/app_theme.dart';
import 'core/utils/platform.dart';
import 'core/widgets/window_frame.dart';
import 'features/home/presentation/pages/home_page.dart';
import 'features/home/presentation/pages/mobile_shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

class IptvApp extends StatelessWidget {
  const IptvApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Ponte temporária para pacotes que ainda usam package:flutter/material.dart.
      // ignore: deprecated_member_use
      builder: (context, child) => MaterialUiCompatibilityBridge(
        child: isDesktop ? DesktopWindowFrame(child: child!) : child!,
      ),
      title: 'Lume IPTV',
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
      // Celular (lado menor < 600): abas; tablet e desktop: barra lateral.
      // O lado menor não muda ao girar, então o player deitado não troca a tela.
      home: Builder(
        builder: (context) =>
            MediaQuery.sizeOf(context).shortestSide < 600 ? const MobileShell() : const HomePage(),
      ),
    );
  }
}

class _BackIntent extends Intent {
  const _BackIntent();
}
