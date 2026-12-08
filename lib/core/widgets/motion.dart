import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

/// Área tocável que encolhe com mola ao pressionar (e cresce um pouco sob o
/// mouse quando [hoverScale] > 1). Para navegação por teclado use
/// `FocusableTile`.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.95,
    this.hoverScale = 1,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final double hoverScale;
  final String? semanticLabel;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _pressed = false;
  bool _hovered = false;

  void _set({bool? pressed, bool? hovered}) {
    final p = pressed ?? _pressed;
    final h = hovered ?? _hovered;
    if (p == _pressed && h == _hovered) return;
    setState(() {
      _pressed = p;
      _hovered = h;
    });
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    final scale = _pressed ? widget.pressedScale : (_hovered ? widget.hoverScale : 1.0);
    return Semantics(
      button: enabled,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => _set(hovered: true),
        onExit: (_) => _set(hovered: false, pressed: false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onTapDown: enabled ? (_) => _set(pressed: true) : null,
          onTapUp: enabled ? (_) => _set(pressed: false) : null,
          onTapCancel: enabled ? () => _set(pressed: false) : null,
          child: AnimatedScale(
            scale: scale,
            duration: AppMotion.reduced(context) ? Duration.zero : AppMotion.press,
            curve: AppMotion.spring,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Entrada única: sobe [offset] px enquanto aparece. [index] cria a cascata
/// (45 ms por item, até o 10º). Não usa timers: o atraso é um intervalo da
/// própria animação.
class FadeRise extends StatefulWidget {
  const FadeRise({super.key, required this.child, this.index = 0, this.offset = 22});

  final Widget child;
  final int index;
  final double offset;

  @override
  State<FadeRise> createState() => _FadeRiseState();
}

class _FadeRiseState extends State<FadeRise> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _t;

  @override
  void initState() {
    super.initState();
    final delay = AppMotion.stagger * math.min(widget.index, 10);
    final total = delay + AppMotion.enter;
    _c = AnimationController(vsync: this, duration: total);
    final start = delay.inMicroseconds / total.inMicroseconds;
    _t = CurvedAnimation(parent: _c, curve: Interval(start, 1, curve: AppMotion.emphasized));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status != AnimationStatus.dismissed) return;
    if (AppMotion.reduced(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      builder: (_, child) => Opacity(
        opacity: _t.value.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, widget.offset * (1 - _t.value)), child: child),
      ),
      child: widget.child,
    );
  }
}

/// Conteúdo de aba: ao ficar ativo, aparece subindo 12 px. Os inativos ficam
/// montados (o [IndexedStack] de fora decide quem aparece).
class TabReveal extends StatefulWidget {
  const TabReveal({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<TabReveal> createState() => _TabRevealState();
}

class _TabRevealState extends State<TabReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: AppMotion.enter, value: 1);
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: AppMotion.emphasized);

  @override
  void didUpdateWidget(TabReveal old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active && !AppMotion.reduced(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _t,
        builder: (_, child) => Opacity(
          opacity: (0.2 + 0.8 * _t.value).clamp(0.0, 1.0),
          child: Transform.translate(offset: Offset(0, 12 * (1 - _t.value)), child: child),
        ),
        child: widget.child,
      );
}

/// Ponto coral com um anel que se expande: "ao vivo".
class LiveDot extends StatefulWidget {
  const LiveDot({super.key, this.size = 8, this.color = AppColors.live});

  final double size;
  final Color color;

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dot = DecoratedBox(decoration: BoxDecoration(color: widget.color, shape: BoxShape.circle));
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            if (_c.isAnimating)
              AnimatedBuilder(
                animation: _c,
                builder: (_, child) {
                  final t = Curves.easeOut.transform(_c.value);
                  return Opacity(
                    opacity: 0.55 * (1 - t),
                    child: Transform.scale(scale: 1 + 2.2 * t, child: child),
                  );
                },
                child: dot,
              ),
            dot,
          ],
        ),
      ),
    );
  }
}

/// Três barrinhas de equalizador: "tocando agora".
class Equalizer extends StatefulWidget {
  const Equalizer({super.key, this.color = AppColors.live, this.height = 14});

  final Color color;
  final double height;

  @override
  State<Equalizer> createState() => _EqualizerState();
}

class _EqualizerState extends State<Equalizer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _c.value = 0.5;
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Tocando',
      child: RepaintBoundary(
        child: SizedBox(
          width: 13,
          height: widget.height,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) => Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final phase in const [0.0, 0.4, 0.7])
                  Transform.scale(
                    alignment: Alignment.bottomCenter,
                    scaleY: 0.3 + 0.7 * (0.5 + 0.5 * math.sin((_c.value + phase) * 2 * math.pi)),
                    child: Container(
                      width: 3,
                      height: widget.height,
                      decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra de progresso que cresce da esquerda ao aparecer e ao mudar de valor.
class GrowBar extends StatelessWidget {
  const GrowBar({
    super.key,
    required this.value,
    this.color = AppColors.accent,
    this.trackColor = AppColors.track,
    this.height = 4,
  });

  final double value;
  final Color color;
  final Color trackColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final v = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    final bar = DecoratedBox(
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: ColoredBox(
          color: trackColor,
          child: AppMotion.reduced(context)
              ? FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: v, child: bar)
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: v),
                  duration: const Duration(milliseconds: 1100),
                  curve: AppMotion.emphasized,
                  builder: (_, t, child) => Transform.scale(
                    alignment: Alignment.centerLeft,
                    scaleX: t,
                    child: child,
                  ),
                  child: bar,
                ),
        ),
      ),
    );
  }
}

/// Zoom lento (efeito Ken Burns) enquanto [active]: de 1,14 a 1,02 em 6 s.
class KenBurns extends StatefulWidget {
  const KenBurns({super.key, required this.child, this.active = true});

  final Widget child;
  final bool active;

  @override
  State<KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<KenBurns> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6));
  late final Animation<double> _t = CurvedAnimation(parent: _c, curve: const Cubic(0.2, 0.6, 0.3, 1));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync(restart: false);
  }

  @override
  void didUpdateWidget(KenBurns old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active) _sync(restart: widget.active);
  }

  void _sync({required bool restart}) {
    if (AppMotion.reduced(context) || !widget.active) {
      _c.value = 1;
    } else if (restart || _c.status == AnimationStatus.dismissed) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
        child: AnimatedBuilder(
          animation: _t,
          builder: (_, child) => Transform.scale(
            scale: 1.14 - 0.12 * _t.value,
            alignment: const Alignment(0.2, -0.1),
            child: child,
          ),
          child: widget.child,
        ),
      );
}
