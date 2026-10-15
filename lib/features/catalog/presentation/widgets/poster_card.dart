import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/focusable_tile.dart';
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
      focusScale: 1.05,
      padding: const EdgeInsets.all(6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: Colors.black26,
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
                      child: Icon(Icons.star, color: AppColors.warning, size: 22),
                    ),
                  if (progress != null && progress! > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        color: AppColors.accent,
                        backgroundColor: Colors.black54,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
          if (item.year != null) Text(item.year!, style: const TextStyle(fontSize: 11)),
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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(4)),
      child: Text(text, style: const TextStyle(fontSize: 11, color: Colors.white)),
    );
  }
}
