import 'package:material_ui/material_ui.dart';

/// Movimento do sistema Aurora. Só transform e opacidade animam, e tudo
/// respeita "reduzir movimento" do sistema ([reduced]).
abstract final class AppMotion {
  /// Toques e pílulas: mola com um pouco de sobra.
  static const spring = Cubic(0.34, 1.5, 0.5, 1);
  static const springSoft = Cubic(0.34, 1.3, 0.5, 1);

  /// Entradas: chega rápido e assenta devagar.
  static const emphasized = Cubic(0.22, 1, 0.36, 1);

  /// Folhas que sobem de baixo.
  static const sheet = Cubic(0.32, 0.72, 0, 1);

  /// Saídas: mais rápidas que a entrada.
  static const exit = Cubic(0.4, 0, 1, 1);
  static const standard = Cubic(0.4, 0, 0.2, 1);

  static const fast = Duration(milliseconds: 220);
  static const press = Duration(milliseconds: 450);
  static const enter = Duration(milliseconds: 650);
  static const sheetIn = Duration(milliseconds: 560);
  static const sheetOut = Duration(milliseconds: 340);
  static const crossfade = Duration(milliseconds: 900);

  /// Intervalo da cascata de itens; a partir do 10º todos entram juntos.
  static const stagger = Duration(milliseconds: 45);

  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}
