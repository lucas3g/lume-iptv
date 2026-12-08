/// Qual motor toca cada URL no iPhone.
///
/// O AVPlayer (AirPlay, PiP) abre HLS e os contêineres da Apple; MKV, AVI e
/// MPEG-TS cru ficam com o media_kit (libmpv).
abstract final class EngineSelector {
  static const _avExtensions = {'m3u8', 'mp4', 'm4v', 'mov'};

  static bool prefersAvPlayer(String url) {
    final path = Uri.tryParse(url)?.path ?? url;
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot < path.lastIndexOf('/')) return false;
    return _avExtensions.contains(path.substring(dot + 1).toLowerCase());
  }
}
