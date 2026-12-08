import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/focusable_tile.dart';

class CategoryEntry {
  const CategoryEntry({
    required this.id,
    required this.name,
    required this.count,
    this.icon,
    this.locked = false,
  });

  final String id;
  final String name;
  final int count;
  final IconData? icon;
  final bool locked;
}

/// Coluna de categorias (TV, filmes e séries).
class CategoryColumn extends StatelessWidget {
  const CategoryColumn({
    super.key,
    required this.entries,
    required this.selectedId,
    required this.onSelected,
    this.width = 280,
  });

  final List<CategoryEntry> entries;
  final String selectedId;
  final ValueChanged<CategoryEntry> onSelected;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: FocusTraversalGroup(
        child: ListView.builder(
          padding: const EdgeInsets.symmetric(vertical: 8),
          itemCount: entries.length,
          itemBuilder: (context, i) {
            final e = entries[i];
            final selected = e.id == selectedId;
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: FocusableTile(
                onTap: () => onSelected(e),
                color: selected ? AppColors.text : Colors.transparent,
                foreground: selected ? AppColors.background : AppColors.textSoft,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: Row(
                  children: [
                    if (e.icon != null) ...[Icon(e.icon, size: 17), const SizedBox(width: 10)],
                    Expanded(
                      child: Text(
                        e.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
                      ),
                    ),
                    if (e.locked) const Icon(Icons.lock, size: 15),
                    const SizedBox(width: 6),
                    Opacity(opacity: 0.7, child: Text('${e.count}', style: const TextStyle(fontSize: 12))),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Campo de busca compacto usado no topo das listas.
class SearchField extends StatelessWidget {
  const SearchField({super.key, required this.onChanged, this.hint = 'Buscar'});

  final ValueChanged<String> onChanged;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search, size: 20),
        isDense: true,
      ),
    );
  }
}
