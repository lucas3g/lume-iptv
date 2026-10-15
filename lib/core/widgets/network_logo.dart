import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

class NetworkLogo extends StatelessWidget {
  const NetworkLogo({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.placeholderIcon = Icons.tv,
  });

  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final placeholder = SizedBox(
      width: width,
      height: height,
      child: Icon(placeholderIcon, color: Colors.white24),
    );
    final u = url;
    if (u == null || u.isEmpty || !u.startsWith('http')) return placeholder;
    return CachedNetworkImage(
      imageUrl: u,
      width: width,
      height: height,
      fit: fit,
      placeholder: (_, _) => placeholder,
      errorWidget: (_, _, _) => placeholder,
    );
  }
}
