import 'package:material_ui/material_ui.dart';

import '../theme/app_motion.dart';

/// Rota dos detalhes: no celular sobe de baixo como uma folha; no desktop
/// aparece crescendo de 94%. A tela de trás escurece nos dois casos.
Route<T> detailRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: AppMotion.sheetIn,
      reverseTransitionDuration: AppMotion.sheetOut,
      barrierColor: const Color(0x8C08060A),
      pageBuilder: (_, _, _) => page,
      transitionsBuilder: (context, animation, _, child) {
        if (AppMotion.reduced(context)) return FadeTransition(opacity: animation, child: child);
        final size = MediaQuery.sizeOf(context);
        if (size.shortestSide < 600) {
          final t = CurvedAnimation(parent: animation, curve: AppMotion.sheet, reverseCurve: AppMotion.exit);
          return AnimatedBuilder(
            animation: t,
            builder: (_, c) => Transform.translate(offset: Offset(0, size.height * (1 - t.value)), child: c),
            child: child,
          );
        }
        final t = CurvedAnimation(parent: animation, curve: AppMotion.emphasized, reverseCurve: AppMotion.exit);
        return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: AppMotion.standard),
          child: AnimatedBuilder(
            animation: t,
            builder: (_, c) => Transform.scale(scale: 0.94 + 0.06 * t.value, child: c),
            child: child,
          ),
        );
      },
    );
