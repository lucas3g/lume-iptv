import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';

class AuroraTab {
  const AuroraTab({required this.label, required this.icon, required this.selectedIcon});

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Barra de abas flutuante do celular: vidro escuro desfocado e uma pílula
/// damasco que desliza com mola até a aba escolhida.
class AuroraTabBar extends StatelessWidget {
  const AuroraTabBar({super.key, required this.tabs, required this.index, required this.onSelected});

  final List<AuroraTab> tabs;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    final duration = reduced ? Duration.zero : const Duration(milliseconds: 600);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottom > 0 ? bottom : 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 20))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: 66,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xDB1E1A23),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.border),
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth / tabs.length;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: duration,
                        curve: AppMotion.springSoft,
                        left: w * index,
                        top: 0,
                        bottom: 0,
                        width: w,
                        child: const DecoratedBox(
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            borderRadius: BorderRadius.all(Radius.circular(18)),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (var i = 0; i < tabs.length; i++)
                            Expanded(
                              child: _TabButton(
                                tab: tabs[i],
                                selected: i == index,
                                duration: duration,
                                onTap: () => onSelected(i),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({required this.tab, required this.selected, required this.duration, required this.onTap});

  final AuroraTab tab;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.onAccent : AppColors.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedSlide(
              offset: Offset(0, selected ? -0.05 : 0),
              duration: duration,
              curve: AppMotion.spring,
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: color),
                duration: duration == Duration.zero ? Duration.zero : const Duration(milliseconds: 350),
                builder: (_, c, _) => Icon(selected ? tab.selectedIcon : tab.icon, size: 22, color: c),
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: duration == Duration.zero ? Duration.zero : const Duration(milliseconds: 350),
              style: TextStyle(fontFamily: 'Inter', fontSize: 10.5, fontWeight: FontWeight.w600, color: color),
              child: Text(tab.label, maxLines: 1),
            ),
          ],
        ),
      ),
    );
  }
}
