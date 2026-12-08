import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/network_logo.dart';
import '../../domain/entities/vod_item.dart';

class PosterCard extends StatelessWidget {
  const PosterCard({
    super.key,
    required this.item,
    required this.onTap,
    this.onFocused,
    this.onLongPress,
    this.isFavorite = false,
    this.progress,
    this.autofocus = false,
  });

  final VodItem item;
  final VoidCallback onTap;
  final VoidCallback? onFocused;
  final VoidCallback? onLongPress;
  final bool isFavorite;
  final double? progress;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return FocusableTile(
      autofocus: autofocus,
      onTap: onTap,
      onLongPress: onLongPress,
      onFocusChange: (f) {
        if (f) onFocused?.call();
      },
      focusScale: 1.04,
      color: Colors.transparent,
      borderRadius: 18,
      padding: const EdgeInsets.all(4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: AppColors.surface,
                    child: NetworkLogo(
                      url: item.poster,
                      fit: BoxFit.cover,
                      placeholderIcon: Icons.movie,
                    ),
                  ),
                  if (item.rating != null)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: _Badge(text: '★ ${item.rating!.toStringAsFixed(1)}'),
                    ),
                  if (isFavorite)
                    const Positioned(
                      right: 6,
                      top: 6,
                      child: Icon(Icons.star, color: AppColors.favorite, size: 20),
                    ),
                  if (progress != null && progress! > 0)
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 8,
                      child: GrowBar(value: progress!, trackColor: const Color(0x8C121016)),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.25)),
          if (item.year != null)
            Text(item.year!, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(color: const Color(0xB3121016), borderRadius: BorderRadius.circular(999)),
      child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.text)),
    );
  }
}
