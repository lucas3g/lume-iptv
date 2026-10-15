import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

/// Item navegável por teclado/controle: foco = fundo branco e texto escuro,
/// como no app original. Enter/Espaço ativam; seleção mostra borda branca.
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
    this.borderRadius = 10,
    this.color = AppColors.surface,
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
  final double focusScale;
  final ValueChanged<bool>? onFocusChange;

  @override
  State<FocusableTile> createState() => _FocusableTileState();
}

class _FocusableTileState extends State<FocusableTile> {
  bool _focused = false;
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final highlighted = _focused || _hovered;
    return FocusableActionDetector(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      mouseCursor: SystemMouseCursors.click,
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
            duration: const Duration(milliseconds: 120),
          );
        }
        widget.onFocusChange?.call(v);
      },
      child: GestureDetector(
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        child: AnimatedScale(
          scale: _focused ? widget.focusScale : 1,
          duration: const Duration(milliseconds: 120),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: widget.padding,
            decoration: BoxDecoration(
              color: highlighted ? AppColors.focus : widget.color,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: widget.selected ? AppColors.focus : AppColors.border,
                width: 2,
              ),
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: highlighted ? AppColors.onFocus : Colors.white,
              ),
              child: IconTheme.merge(
                data: IconThemeData(
                  color: highlighted ? AppColors.onFocus : Colors.white,
                ),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
