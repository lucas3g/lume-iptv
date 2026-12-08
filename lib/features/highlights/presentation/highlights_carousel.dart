import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/motion.dart';
import '../domain/highlight.dart';

/// Destaques do TMDB que existem na playlist, como um bloco de cinema: as
/// imagens se dissolvem uma na outra com zoom lento e a barra do destaque
/// ativo enche até o próximo (6 s). Deslizar troca; [wide] é o layout do
/// desktop, com miniaturas para escolher.
class HighlightsCarousel extends StatefulWidget {
  const HighlightsCarousel({super.key, required this.items, required this.onOpen, this.wide = false});

  final List<MatchedHighlight> items;
  final ValueChanged<MatchedHighlight> onOpen;
  final bool wide;

  @override
  State<HighlightsCarousel> createState() => _HighlightsCarouselState();
}

class _HighlightsCarouselState extends State<HighlightsCarousel> with SingleTickerProviderStateMixin {
  static const _slideTime = Duration(seconds: 6);

  /// Tempo do destaque atual; ao terminar, passa para o próximo.
  late final AnimationController _clock = AnimationController(vsync: this, duration: _slideTime)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) _go(_index + 1);
    });
  int _index = 0;

  List<MatchedHighlight> get _items => widget.items.take(8).toList();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restartClock();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  void _restartClock() {
    if (_items.length < 2 || AppMotion.reduced(context)) {
      _clock.stop();
      return;
    }
    _clock.forward(from: 0);
  }

  void _go(int i) {
    final n = _items.length;
    if (n == 0) return;
    setState(() => _index = (i % n + n) % n);
    _restartClock();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    if (items.isEmpty) return const SizedBox.shrink();
    final current = items[_index.clamp(0, items.length - 1)];
    final reduced = AppMotion.reduced(context);

    return LayoutBuilder(
      builder: (context, box) {
        final wide = widget.wide;
        final height = wide ? 460.0 : (box.maxWidth * 1.12).clamp(360.0, 470.0);
        final showThumbs = wide && box.maxWidth >= 1000 && items.length > 1;
        return GestureDetector(
          onHorizontalDragEnd: (d) {
            final v = d.primaryVelocity ?? 0;
            if (v.abs() > 200) _go(_index + (v < 0 ? 1 : -1));
          },
          child: SizedBox(
            height: height,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(wide ? 26 : 28),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const ColoredBox(color: AppColors.surface),
                  AnimatedSwitcher(
                    duration: reduced ? Duration.zero : AppMotion.crossfade,
                    switchInCurve: AppMotion.standard,
                    switchOutCurve: AppMotion.standard,
                    layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, ?cur]),
                    child: _Slide(
                      key: ValueKey(current.highlight.tmdbId),
                      item: current,
                      wide: wide,
                      onOpen: () => widget.onOpen(current),
                    ),
                  ),
                  Positioned(
                    left: wide ? 48 : 22,
                    right: wide ? null : 22,
                    bottom: wide ? 40 : 18,
                    child: Row(
                      mainAxisSize: wide ? MainAxisSize.min : MainAxisSize.max,
                      children: [
                        _HeroButton(label: 'Assistir', solid: true, onTap: () => widget.onOpen(current)),
                        if (wide) ...[
                          const SizedBox(width: 10),
                          _HeroButton(label: 'Mais detalhes', onTap: () => widget.onOpen(current)),
                        ],
                        if (!wide) const Spacer(),
                        if (!showThumbs && items.length > 1)
                          Padding(
                            padding: EdgeInsets.only(left: wide ? 24 : 0),
                            child: _Dots(count: items.length, index: _index, clock: _clock, onTap: _go),
                          ),
                      ],
                    ),
                  ),
                  if (showThumbs)
                    Positioned(
                      right: 24,
                      bottom: 24,
                      child: Row(
                        children: [
                          for (var i = 0; i < items.length && i < 5; i++)
                            Padding(
                              padding: const EdgeInsets.only(left: 12),
                              child: _Thumb(
                                item: items[i],
                                active: i == _index,
                                clock: _clock,
                                onTap: () => _go(i),
                              ),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({super.key, required this.item, required this.wide, required this.onOpen});

  final MatchedHighlight item;
  final bool wide;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final h = item.highlight;
    final tag = [
      'Em alta',
      if (h.isSeries) 'Série' else 'Filme',
      if (h.year.isNotEmpty) h.year,
    ].join(' · ');
    return GestureDetector(
      onTap: onOpen,
      child: Stack(
        fit: StackFit.expand,
        children: [
          KenBurns(
            child: CachedNetworkImage(
              imageUrl: wide ? h.backdropLargeUrl : h.backdropUrl,
              fit: BoxFit.cover,
              fadeInDuration: const Duration(milliseconds: 400),
              errorWidget: (_, _, _) => const ColoredBox(color: AppColors.surfaceHigh),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: wide
                  ? const LinearGradient(
                      colors: [Color(0xEB121016), Color(0x8C121016), Color(0x00121016)],
                      stops: [0, 0.4, 0.72],
                    )
                  : const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00121016), Color(0xEB121016)],
                      stops: [0.3, 0.9],
                    ),
            ),
          ),
          if (wide)
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xB3121016), Color(0x00121016)],
                  stops: [0, 0.4],
                ),
              ),
            ),
          Positioned(
            left: wide ? 48 : 22,
            right: wide ? null : 22,
            top: wide ? 60 : null,
            bottom: wide ? null : 74,
            width: wide ? 520 : null,
            child: FadeRise(
              offset: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      tag.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.8,
                        color: AppColors.onAccent,
                      ),
                    ),
                  ),
                  SizedBox(height: wide ? 14 : 10),
                  Text(
                    h.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.hero(wide ? 64 : 36),
                  ),
                  if (h.overview.isNotEmpty) ...[
                    SizedBox(height: wide ? 14 : 10),
                    Text(
                      h.overview,
                      maxLines: wide ? 3 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: wide ? 15 : 13, height: 1.5, color: AppColors.textSoft),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroButton extends StatelessWidget {
  const _HeroButton({required this.label, required this.onTap, this.solid = false});

  final String label;
  final VoidCallback onTap;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      hoverScale: 1.03,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: solid ? AppColors.text : const Color(0x29F5EFE6),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (solid) ...[
              const Icon(Icons.play_arrow_rounded, size: 22, color: AppColors.background),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: solid ? AppColors.background : AppColors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Barrinhas: a ativa é mais larga e enche com o relógio do destaque.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.index, required this.clock, required this.onTap});

  final int count;
  final int index;
  final Animation<double> clock;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          GestureDetector(
            onTap: () => onTap(i),
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 12),
              child: AnimatedContainer(
                duration: reduced ? Duration.zero : const Duration(milliseconds: 600),
                curve: AppMotion.springSoft,
                width: i == index ? 28 : 10,
                height: 4,
                child: _FillBar(active: i == index, clock: clock),
              ),
            ),
          ),
      ],
    );
  }
}

class _FillBar extends StatelessWidget {
  const _FillBar({required this.active, required this.clock});

  final bool active;
  final Animation<double> clock;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: ColoredBox(
        color: const Color(0x40F5EFE6),
        child: active
            ? AnimatedBuilder(
                animation: clock,
                builder: (_, child) => Transform.scale(
                  alignment: Alignment.centerLeft,
                  scaleX: clock.isAnimating || clock.value > 0 ? clock.value : 1,
                  child: child,
                ),
                child: const SizedBox.expand(child: ColoredBox(color: AppColors.text)),
              )
            : const SizedBox.expand(),
      ),
    );
  }
}

/// Miniatura do desktop: a ativa sobe 6 px, ganha anel marfim e barra.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.item, required this.active, required this.clock, required this.onTap});

  final MatchedHighlight item;
  final bool active;
  final Animation<double> clock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    final duration = reduced ? Duration.zero : const Duration(milliseconds: 500);
    return Pressable(
      onTap: onTap,
      hoverScale: 1.04,
      semanticLabel: 'Ver ${item.highlight.title}',
      child: AnimatedSlide(
        offset: Offset(0, active ? -0.07 : 0),
        duration: duration,
        curve: AppMotion.springSoft,
        child: AnimatedOpacity(
          opacity: active ? 1 : 0.7,
          duration: duration,
          child: Container(
            width: 150,
            height: 88,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: active ? AppColors.text : Colors.transparent, width: 2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  CachedNetworkImage(
                    imageUrl: item.highlight.backdropUrl,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) => const ColoredBox(color: AppColors.surfaceHigh),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00121016), Color(0xD9121016)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 10,
                    child: Text(
                      item.highlight.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.title(13),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 3,
                    child: _FillBar(active: active, clock: clock),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
