import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// Item navegável por teclado/controle. Foco ou mouse por cima = anel damasco,
/// fundo um pouco mais claro e leve ampliação com mola; [selected] = anel
/// damasco mais fraco. Enter/Espaço ativam.
class FocusableTile extends StatefulWidget {
  const FocusableTile({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.autofocus = false,
    this.focusNode,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    this.borderRadius = 12,
    this.color = AppColors.surface,
    this.foreground = AppColors.text,
    this.focusScale = 1.0,
    this.onFocusChange,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool autofocus;
  final FocusNode? focusNode;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color color;

  /// Cor do texto e dos ícones dentro do item.
  final Color foreground;
  final double focusScale;
  final ValueChanged<bool>? onFocusChange;

  @override
  State<FocusableTile> createState() => _FocusableTileState();
}

class _FocusableTileState extends State<FocusableTile> {
  bool _focused = false;
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final highlighted = _focused || _hovered;
    final reduced = AppMotion.reduced(context);
    final ring = _focused
        ? AppColors.focus
        : widget.selected
            ? AppColors.accent.withValues(alpha: 0.55)
            : _hovered
                ? AppColors.text.withValues(alpha: 0.14)
                : (widget.color.a == 0 ? Colors.transparent : AppColors.border);
    final base = widget.color;
    final fill = highlighted && base.a > 0 ? Color.lerp(base, AppColors.text, 0.06)! : base;
    final scale = _pressed ? 0.97 : (_focused ? widget.focusScale : 1.0);
    return FocusableActionDetector(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      mouseCursor: widget.onTap != null ? SystemMouseCursors.click : MouseCursor.defer,
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.select): ActivateIntent(),
      },
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => widget.onTap?.call(),
        ),
      },
      onShowHoverHighlight: (v) => setState(() => _hovered = v),
      onFocusChange: (v) {
        setState(() => _focused = v);
        if (v) {
          Scrollable.ensureVisible(
            context,
            alignment: 0.5,
            duration: reduced ? Duration.zero : const Duration(milliseconds: 260),
            curve: AppMotion.emphasized,
          );
        }
        widget.onFocusChange?.call(v);
      },
      child: GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
        onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
        onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
        child: AnimatedScale(
          scale: scale,
          duration: reduced ? Duration.zero : AppMotion.press,
          curve: AppMotion.spring,
          child: AnimatedContainer(
            duration: reduced ? Duration.zero : AppMotion.fast,
            curve: AppMotion.standard,
            padding: widget.padding,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(color: ring, width: 1.5),
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: widget.foreground),
              child: IconTheme.merge(
                data: IconThemeData(color: widget.foreground),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
