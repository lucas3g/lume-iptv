import '../entities/playback.dart';

/// Porta para o motor de reprodução (DIP): o bloc não conhece o media_kit.
abstract interface class MediaEngine {
  Stream<bool> get playing;
  Stream<bool> get buffering;
  Stream<bool> get completed;
  Stream<Duration> get position;
  Stream<Duration> get duration;
  Stream<String> get errors;
  Stream<MediaTracks> get tracks;

  Future<void> open(String url, {Duration start = Duration.zero});
  Future<void> playOrPause();
  Future<void> seek(Duration position);
  Future<void> selectAudio(String id);
  Future<void> selectSubtitle(String? id);
  Future<void> stop();
  Future<void> dispose();
}
