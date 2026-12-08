import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_motion.dart';

abstract final class AppTheme {
  /// Família dos títulos; o resto do app usa Inter.
  static const display = 'Bricolage';

  /// Título de destaque (Bricolage 800, espaçamento apertado).
  static TextStyle hero(double size) => TextStyle(
        fontFamily: display,
        fontWeight: FontWeight.w800,
        fontSize: size,
        height: 1.0,
        letterSpacing: -size * 0.03,
        color: AppColors.text,
      );

  /// Título de seção (Bricolage 700).
  static TextStyle title(double size) => TextStyle(
        fontFamily: display,
        fontWeight: FontWeight.w700,
        fontSize: size,
        height: 1.15,
        letterSpacing: -size * 0.015,
        color: AppColors.text,
      );

  /// Rótulo pequeno em caixa alta (cabeçalhos de lista, "AO VIVO").
  static const overline = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.9,
    color: AppColors.textMuted,
  );

  static ThemeData get dark {
    const scheme = ColorScheme.dark(
      primary: AppColors.accent,
      onPrimary: AppColors.onAccent,
      secondary: AppColors.accent,
      onSecondary: AppColors.onAccent,
      surface: AppColors.background,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textSecondary,
      surfaceContainerLowest: AppColors.ink,
      surfaceContainerLow: AppColors.surface,
      surfaceContainer: AppColors.surface,
      surfaceContainerHigh: AppColors.surfaceHigh,
      surfaceContainerHighest: AppColors.track,
      error: AppColors.live,
      onError: AppColors.onAccent,
      outline: AppColors.textMuted,
      outlineVariant: AppColors.border,
    );
    final base = ThemeData(useMaterial3: true, brightness: Brightness.dark, colorScheme: scheme, fontFamily: 'Inter');
    final pill = RoundedRectangleBorder(borderRadius: BorderRadius.circular(16));
    const buttonText = TextStyle(fontFamily: 'Inter', fontSize: 15, fontWeight: FontWeight.w600);
    final input = OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.background,
      textTheme: base.textTheme
          .apply(bodyColor: AppColors.text, displayColor: AppColors.text)
          .copyWith(
            headlineLarge: title(30),
            headlineMedium: title(26),
            headlineSmall: title(22),
            titleLarge: title(20),
          ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: title(22),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.onAccent,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: pill,
          textStyle: buttonText,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.accentSoft, textStyle: buttonText, shape: pill),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.text,
          side: const BorderSide(color: AppColors.track),
          shape: pill,
          textStyle: buttonText,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: title(22),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: AppColors.textMuted,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.surfaceHigh,
        contentTextStyle: const TextStyle(fontFamily: 'Inter', color: AppColors.text, fontSize: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        hintStyle: const TextStyle(color: AppColors.textMuted),
        prefixIconColor: AppColors.textSecondary,
        border: input,
        enabledBorder: input,
        focusedBorder: input.copyWith(borderSide: const BorderSide(color: AppColors.accent, width: 1.5)),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.accent,
        linearTrackColor: AppColors.track,
        circularTrackColor: Colors.transparent,
      ),
      sliderTheme: const SliderThemeData(
        trackHeight: 4,
        activeTrackColor: AppColors.accent,
        inactiveTrackColor: Color(0x38F5EFE6),
        thumbColor: AppColors.text,
        overlayColor: Color(0x29F2A271),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.textSecondary,
        textColor: AppColors.text,
        subtitleTextStyle: TextStyle(fontFamily: 'Inter', color: AppColors.textSecondary, fontSize: 13),
        contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      ),
      dividerTheme: const DividerThemeData(color: AppColors.border, space: 1),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: AppColors.surfaceHigh, borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(fontFamily: 'Inter', color: AppColors.text, fontSize: 12),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.onAccent : AppColors.textSecondary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppColors.accent : Colors.transparent,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: AuroraPageTransitionsBuilder(),
          TargetPlatform.iOS: AuroraPageTransitionsBuilder(),
          TargetPlatform.macOS: AuroraPageTransitionsBuilder(),
          TargetPlatform.windows: AuroraPageTransitionsBuilder(),
          TargetPlatform.linux: AuroraPageTransitionsBuilder(),
        },
      ),
    );
  }

  /// Fundo das telas: tinta com um brilho damasco discreto no canto de cima.
  static const backgroundGradient = BoxDecoration(
    gradient: RadialGradient(
      center: Alignment(-0.8, -1.2),
      radius: 1.3,
      colors: [Color(0xFF281F1F), AppColors.background],
    ),
  );
}

/// Troca de tela: a nova sobe 24 px enquanto aparece; com "reduzir
/// movimento", só dissolve.
class AuroraPageTransitionsBuilder extends PageTransitionsBuilder {
  const AuroraPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final fade = CurvedAnimation(parent: animation, curve: AppMotion.standard, reverseCurve: AppMotion.exit);
    if (AppMotion.reduced(context)) return FadeTransition(opacity: fade, child: child);
    final rise = CurvedAnimation(parent: animation, curve: AppMotion.emphasized, reverseCurve: AppMotion.exit);
    return FadeTransition(
      opacity: fade,
      child: AnimatedBuilder(
        animation: rise,
        builder: (_, c) => Transform.translate(offset: Offset(0, 24 * (1 - rise.value)), child: c),
        child: child,
      ),
    );
  }
}
