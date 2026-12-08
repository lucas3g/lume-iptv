import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/widgets/motion.dart';
import 'category_column.dart';

/// Categorias em faixa rolável (celular e janelas estreitas): pílulas, a
/// escolhida em marfim.
class CategoryChips extends StatelessWidget {
  const CategoryChips({
    super.key,
    required this.entries,
    required this.selectedId,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  final List<CategoryEntry> entries;
  final String selectedId;
  final ValueChanged<CategoryEntry> onSelected;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.reduced(context) ? Duration.zero : const Duration(milliseconds: 300);
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final e = entries[i];
          final selected = e.id == selectedId;
          final fg = selected ? AppColors.background : AppColors.text;
          return Center(
            child: Pressable(
              onTap: () => onSelected(e),
              child: AnimatedContainer(
                duration: duration,
                curve: AppMotion.standard,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: selected ? AppColors.text : AppColors.surfaceHigh,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (e.locked) ...[
                      Icon(Icons.lock, size: 15, color: fg),
                      const SizedBox(width: 6),
                    ] else if (e.icon != null) ...[
                      Icon(e.icon, size: 15, color: fg),
                      const SizedBox(width: 6),
                    ],
                    Text(e.name, style: TextStyle(color: fg, fontSize: 13, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Campo de busca de largura total (celular).
class MobileSearchField extends StatelessWidget {
  const MobileSearchField({super.key, required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        child: TextField(
          onChanged: onChanged,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: const Icon(Icons.search, size: 20),
            isDense: true,
            fillColor: AppColors.surface,
          ),
        ),
      );
}
