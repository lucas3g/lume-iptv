import 'dart:async';

import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../../domain/entities/playback.dart';
import '../../domain/services/media_engine.dart';

/// Implementação com media_kit (libmpv).
class MediaKitEngine implements MediaEngine {
  MediaKitEngine()
      : _player = Player(
          configuration: const PlayerConfiguration(
            title: 'IPTV Player',
            bufferSize: 64 * 1024 * 1024,
          ),
        ) {
    videoController = VideoController(_player);
  }

  final Player _player;

  /// Exposto apenas para o widget de vídeo da camada de apresentação.
  late final VideoController videoController;

  @override
  Stream<bool> get playing => _player.stream.playing;

  @override
  Stream<bool> get buffering => _player.stream.buffering;

  @override
  Stream<bool> get completed => _player.stream.completed;

  @override
  Stream<Duration> get position => _player.stream.position;

  @override
  Stream<Duration> get duration => _player.stream.duration;

  @override
  Stream<String> get errors => _player.stream.error;

  @override
  Stream<MediaTracks> get tracks {
    // Combina a lista de faixas com a faixa selecionada.
    late StreamController<MediaTracks> controller;
    StreamSubscription<Tracks>? s1;
    StreamSubscription<Track>? s2;

    void emit() {
      final all = _player.state.tracks;
      final current = _player.state.track;
      controller.add(MediaTracks(
        audio: [
          for (final t in all.audio.where((t) => t.id != 'auto' && t.id != 'no'))
            MediaTrackInfo(id: t.id, label: _label(t.title, t.language, t.id)),
        ],
        subtitles: [
          for (final t in all.subtitle.where((t) => t.id != 'auto' && t.id != 'no'))
            MediaTrackInfo(id: t.id, label: _label(t.title, t.language, t.id)),
        ],
        selectedAudio: current.audio.id,
        selectedSubtitle: current.subtitle.id == 'no' ? null : current.subtitle.id,
      ));
    }

    controller = StreamController<MediaTracks>(
      onListen: () {
        s1 = _player.stream.tracks.listen((_) => emit());
        s2 = _player.stream.track.listen((_) => emit());
      },
      onCancel: () async {
        await s1?.cancel();
        await s2?.cancel();
      },
    );
    return controller.stream;
  }

  static String _label(String? title, String? language, String id) {
    final parts = [title, language].whereType<String>().where((s) => s.isNotEmpty);
    return parts.isEmpty ? 'Faixa $id' : parts.join(' • ');
  }

  @override
  Future<void> open(String url, {Duration start = Duration.zero}) =>
      _player.open(Media(url, start: start > Duration.zero ? start : null));

  @override
  Future<void> playOrPause() => _player.playOrPause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> selectAudio(String id) async {
    final track = _player.state.tracks.audio.where((t) => t.id == id).firstOrNull;
    if (track != null) await _player.setAudioTrack(track);
  }

  @override
  Future<void> selectSubtitle(String? id) async {
    if (id == null) return _player.setSubtitleTrack(SubtitleTrack.no());
    final track = _player.state.tracks.subtitle.where((t) => t.id == id).firstOrNull;
    if (track != null) await _player.setSubtitleTrack(track);
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}
