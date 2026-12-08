import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

class NetworkLogo extends StatelessWidget {
  const NetworkLogo({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.placeholderIcon = Icons.tv,
    this.fallbackAsset,
  });

  final String? url;
  final double? width;
  final double? height;
  final BoxFit fit;
  final IconData placeholderIcon;

  /// Imagem do pacote usada quando a URL falta ou falha.
  final String? fallbackAsset;

  @override
  Widget build(BuildContext context) {
    final asset = fallbackAsset;
    final placeholder = asset != null
        ? Image.asset(asset, width: width, height: height, fit: BoxFit.contain)
        : SizedBox(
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
