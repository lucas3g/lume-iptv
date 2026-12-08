import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../data/engine/av_player_engine.dart';
import '../../data/engine/hybrid_engine.dart';
import '../../data/engine/media_kit_engine.dart';
import '../../domain/services/media_engine.dart';

/// Superfície de vídeo sem controles próprios do motor.
class VideoSurface extends StatelessWidget {
  const VideoSurface({
    super.key,
    required this.engine,
    this.fit = BoxFit.contain,
  });

  final MediaEngine engine;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final e = engine;
    if (e is HybridEngine) {
      return ValueListenableBuilder<EngineKind?>(
        valueListenable: e.active,
        builder: (_, kind, _) => switch (kind) {
          EngineKind.av => _AvPlayerView(engine: e.av),
          EngineKind.mpv => _mpvVideo(e.mpv),
          null => const ColoredBox(color: Colors.black),
        },
      );
    }
    if (e is MediaKitEngine) return _mpvVideo(e);
    return const ColoredBox(color: Colors.black);
  }

  Widget _mpvVideo(MediaKitEngine e) => Video(
    controller: e.videoController,
    controls: NoVideoControls,
    fit: fit,
    fill: Colors.black,
  );
}

class _AvPlayerView extends StatelessWidget {
  const _AvPlayerView({required this.engine});

  final AvPlayerEngine engine;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<int>(
      future: engine.playerId,
      builder: (_, snap) {
        final id = snap.data;
        if (id == null) return const ColoredBox(color: Colors.black);
        // Os toques ficam com os controles do Flutter por cima.
        return IgnorePointer(
          child: UiKitView(
            key: ValueKey('avplayer-$id'),
            viewType: 'iptv/avplayer-view',
            creationParams: {'id': id},
            creationParamsCodec: const StandardMessageCodec(),
          ),
        );
      },
    );
  }
}

/// Botão do sistema para escolher AirPlay (Apple TV, TV com AirPlay 2).
class AirPlayButton extends StatelessWidget {
  const AirPlayButton({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: const UiKitView(viewType: 'iptv/airplay-button'),
  );
}
