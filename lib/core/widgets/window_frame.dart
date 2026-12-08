import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../theme/app_colors.dart';
import 'lume_mark.dart';

/// Altura da faixa da barra de título transparente do Mac (botões da janela).
const macTitleBarHeight = 28.0;

/// Moldura de todas as telas no desktop (a barra de título nativa fica
/// escondida, ver `main.dart`):
/// - Mac: o conteúdo vai até o topo; a faixa de cima arrasta a janela e entra
///   no padding de cima, então AppBar e SafeArea descem sozinhos.
/// - Windows: barra de título própria no estilo do Windows 11.
class DesktopWindowFrame extends StatelessWidget {
  const DesktopWindowFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (Platform.isMacOS) {
      final mq = MediaQuery.of(context);
      return Stack(
        children: [
          MediaQuery(
            data: mq.copyWith(padding: mq.padding.copyWith(top: mq.padding.top + macTitleBarHeight)),
            child: child,
          ),
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: macTitleBarHeight,
            child: DragToMoveArea(child: SizedBox.expand()),
          ),
        ],
      );
    }
    if (Platform.isWindows) {
      return ColoredBox(
        color: AppColors.ink,
        child: Column(
          children: [
            const WindowsTitleBar(),
            Expanded(child: child),
          ],
        ),
      );
    }
    return child;
  }
}

/// Barra de título do Windows 11: símbolo, nome, área de arrastar e os três
/// botões. Some em tela cheia (player).
class WindowsTitleBar extends StatefulWidget {
  const WindowsTitleBar({super.key});

  @override
  State<WindowsTitleBar> createState() => _WindowsTitleBarState();
}

class _WindowsTitleBarState extends State<WindowsTitleBar> with WindowListener {
  bool _maximized = false;
  bool _fullScreen = false;

  @override
  void initState() {
    super.initState();
    windowManager.addListener(this);
    windowManager.isMaximized().then((v) {
      if (mounted) setState(() => _maximized = v);
    });
  }

  @override
  void dispose() {
    windowManager.removeListener(this);
    super.dispose();
  }

  @override
  void onWindowMaximize() => setState(() => _maximized = true);

  @override
  void onWindowUnmaximize() => setState(() => _maximized = false);

  @override
  void onWindowEnterFullScreen() => setState(() => _fullScreen = true);

  @override
  void onWindowLeaveFullScreen() => setState(() => _fullScreen = false);

  @override
  Widget build(BuildContext context) {
    if (_fullScreen) return const SizedBox.shrink();
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          const SizedBox(width: 14),
          const LumeMark(size: 18),
          const SizedBox(width: 10),
          const Text('Lume IPTV', style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppColors.textSoft)),
          const Expanded(child: DragToMoveArea(child: SizedBox.expand())),
          WindowCaptionButton.minimize(brightness: Brightness.dark, onPressed: windowManager.minimize),
          if (_maximized)
            WindowCaptionButton.unmaximize(brightness: Brightness.dark, onPressed: windowManager.unmaximize)
          else
            WindowCaptionButton.maximize(brightness: Brightness.dark, onPressed: windowManager.maximize),
          WindowCaptionButton.close(brightness: Brightness.dark, onPressed: windowManager.close),
        ],
      ),
    );
  }
}
