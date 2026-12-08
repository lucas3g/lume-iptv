import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/network_logo.dart';
import '../../domain/entities/channel.dart';
import '../../domain/services/bundled_logos.dart';

/// Logo do canal: a do painel e, se faltar ou falhar, a do pacote.
class ChannelLogo extends StatelessWidget {
  const ChannelLogo({super.key, required this.channel, this.width, this.height});

  final Channel channel;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) => NetworkLogo(
        url: channel.logo,
        width: width,
        height: height,
        fallbackAsset: BundledLogos.instance.assetFor(channel.name),
      );
}
