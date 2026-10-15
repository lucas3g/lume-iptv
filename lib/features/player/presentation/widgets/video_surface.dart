import 'package:flutter/material.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../data/engine/media_kit_engine.dart';

/// Superfície de vídeo sem controles próprios do media_kit.
class VideoSurface extends StatelessWidget {
  const VideoSurface({super.key, required this.engine, this.fit = BoxFit.contain});

  final MediaKitEngine engine;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Video(
      controller: engine.videoController,
      controls: NoVideoControls,
      fit: fit,
      fill: Colors.black,
    );
  }
}
