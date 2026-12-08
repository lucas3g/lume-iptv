import 'dart:async';

import 'package:flutter/services.dart';

import '../../domain/entities/playback.dart';
import '../../domain/services/media_engine.dart';

/// AVPlayer nativo do iPhone (ios/Runner/AvPlayerPlugin.swift).
class AvPlayerEngine implements MediaEngine {
  AvPlayerEngine() {
    _init();
  }

  static const _channel = MethodChannel('iptv/avplayer');

  final _id = Completer<int>();
  StreamSubscription<dynamic>? _events;
  bool _disposed = false;

  final _playing = StreamController<bool>.broadcast();
  final _buffering = StreamController<bool>.broadcast();
  final _completed = StreamController<bool>.broadcast();
  final _position = StreamController<Duration>.broadcast();
  final _duration = StreamController<Duration>.broadcast();
  final _errors = StreamController<String>.broadcast();
  final _tracks = StreamController<MediaTracks>.broadcast();

  /// Id do player nativo, para a view de vídeo se ligar a ele.
  Future<int> get playerId => _id.future;

  Future<void> _init() async {
    try {
      final id = await _channel.invokeMethod<int>('create');
      _events = EventChannel('iptv/avplayer/events/$id')
          .receiveBroadcastStream()
          .listen(_onEvent, onError: (Object e) => _errors.add('$e'));
      _id.complete(id);
    } catch (e) {
      _id.completeError(e);
      _errors.add('Player nativo indisponível: $e');
    }
  }

  void _onEvent(dynamic raw) {
    if (raw is! Map || _disposed) return;
    final v = raw['v'];
    switch (raw['e']) {
      case 'playing':
        _playing.add(v == true);
      case 'buffering':
        _buffering.add(v == true);
      case 'completed':
        _completed.add(true);
      case 'position':
        _position.add(Duration(milliseconds: (v as num).toInt()));
      case 'duration':
        _duration.add(Duration(milliseconds: (v as num).toInt()));
      case 'error':
        _errors.add('$v');
      case 'tracks':
        List<MediaTrackInfo> list(Object? labels) => [
          for (final (i, l) in ((labels as List?) ?? const []).indexed)
            MediaTrackInfo(id: '$i', label: '$l'),
        ];
        _tracks.add(
          MediaTracks(
            audio: list(raw['audio']),
            subtitles: list(raw['subtitles']),
            selectedAudio: raw['selectedAudio']?.toString(),
            selectedSubtitle: raw['selectedSubtitle']?.toString(),
          ),
        );
    }
  }

  Future<void> _call(
    String method, [
    Map<String, Object?> args = const {},
  ]) async {
    if (_disposed) return;
    final id = await _id.future;
    await _channel.invokeMethod<void>(method, {'id': id, ...args});
  }

  @override
  Stream<bool> get playing => _playing.stream;
  @override
  Stream<bool> get buffering => _buffering.stream;
  @override
  Stream<bool> get completed => _completed.stream;
  @override
  Stream<Duration> get position => _position.stream;
  @override
  Stream<Duration> get duration => _duration.stream;
  @override
  Stream<String> get errors => _errors.stream;
  @override
  Stream<MediaTracks> get tracks => _tracks.stream;

  @override
  Future<void> open(String url, {Duration start = Duration.zero}) =>
      _call('open', {'url': url, 'startMs': start.inMilliseconds});

  @override
  Future<void> playOrPause() => _call('playOrPause');

  @override
  Future<void> seek(Duration position) =>
      _call('seek', {'ms': position.inMilliseconds});

  @override
  Future<void> selectAudio(String id) =>
      _call('selectAudio', {'index': int.tryParse(id)});

  @override
  Future<void> selectSubtitle(String? id) =>
      _call('selectSubtitle', {'index': id == null ? null : int.tryParse(id)});

  @override
  Future<void> stop() => _call('stop');

  /// Liga/desliga a janelinha (picture in picture).
  Future<void> togglePip() => _call('startPip');

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await _call('dispose').catchError((Object _) {});
    _disposed = true;
    await _events?.cancel();
    for (final c in [
      _playing,
      _buffering,
      _completed,
      _position,
      _duration,
      _errors,
      _tracks,
    ]) {
      await c.close();
    }
  }
}
