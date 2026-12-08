import 'package:material_ui/material_ui.dart';

/// Paleta "Aurora": o sol nascendo atrás da tela do ícone do Lume.
/// Fundo tinta-ameixa (nunca preto puro), damasco como única cor de ação e
/// coral só para o que está ao vivo. Todo texto passa em AA (4,5:1) sobre
/// [background], [surface] e [surfaceHigh].
abstract final class AppColors {
  /// Atrás de tudo: janela, player e cantos arredondados.
  static const ink = Color(0xFF0C0A0F);
  static const background = Color(0xFF121016);

  /// Camada 1: cartões e listas.
  static const surface = Color(0xFF1B1820);

  /// Camada 2: item selecionado e botões neutros.
  static const surfaceHigh = Color(0xFF24202B);

  /// Trilho das barras de progresso.
  static const track = Color(0xFF2E2935);

  /// Marfim (16,5:1).
  static const text = Color(0xFFF5EFE6);

  /// Sinopses e textos longos (12:1).
  static const textSoft = Color(0xFFD6CDD3);

  /// Textos de apoio (7,9:1).
  static const textSecondary = Color(0xFFADA4B3);

  /// Legendas e números de canal (5,9:1; 4,9:1 sobre [surfaceHigh]).
  static const textMuted = Color(0xFF958C9D);

  /// Damasco: ação principal, progresso, seleção.
  static const accent = Color(0xFFF2A271);
  static const accentSoft = Color(0xFFF7C09B);
  static const onAccent = Color(0xFF2A160C);

  /// Coral: reservado para "ao vivo".
  static const live = Color(0xFFEF7A65);

  /// Areia: estrela de favorito.
  static const favorite = Color(0xFFE8C58C);

  static const border = Color(0x14F5EFE6);

  /// Foco por teclado/controle.
  static const focus = accent;
  static const onFocus = background;

  static const warning = favorite;
  static const danger = live;
}
