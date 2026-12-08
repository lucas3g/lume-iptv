import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/playback.dart';
import '../../domain/services/engine_selector.dart';
import '../../domain/services/media_engine.dart';
import 'av_player_engine.dart';
import 'media_kit_engine.dart';

enum EngineKind { av, mpv }

/// Motor do iPhone: AVPlayer quando dá (AirPlay, PiP), media_kit para o
/// resto. Se o AVPlayer falhar antes de tocar, a mesma URL vai para o
/// media_kit uma vez. O bloc só vê um [MediaEngine].
class HybridEngine implements MediaEngine {
  HybridEngine(this._createAv, this._createMpv);

  final AvPlayerEngine Function() _createAv;
  final MediaKitEngine Function() _createMpv;

  /// Motor com o vídeo na tela (a superfície troca de widget com ele).
  final ValueNotifier<EngineKind?> active = ValueNotifier(null);

  AvPlayerEngine? _av;
  MediaKitEngine? _mpv;
  final _subs = <StreamSubscription<dynamic>>[];

  String? _url;
  Duration _start = Duration.zero;
  bool _avPlayed = false;
  bool _fellBack = false;

  final _playing = StreamController<bool>.broadcast();
  final _buffering = StreamController<bool>.broadcast();
  final _completed = StreamController<bool>.broadcast();
  final _position = StreamController<Duration>.broadcast();
  final _duration = StreamController<Duration>.broadcast();
  final _errors = StreamController<String>.broadcast();
  final _tracks = StreamController<MediaTracks>.broadcast();

  AvPlayerEngine get av => _av ??= _bind(_createAv(), EngineKind.av);
  MediaKitEngine get mpv => _mpv ??= _bind(_createMpv(), EngineKind.mpv);

  MediaEngine? get _current => switch (active.value) {
    EngineKind.av => _av,
    EngineKind.mpv => _mpv,
    null => null,
  };

  T _bind<T extends MediaEngine>(T e, EngineKind kind) {
    void Function(V) only<V>(StreamController<V> c) => (v) {
      if (active.value == kind && !c.isClosed) c.add(v);
    };
    _subs.addAll([
      e.playing.listen((v) {
        if (kind == EngineKind.av && v) _avPlayed = true;
        only(_playing)(v);
      }),
      e.buffering.listen(only(_buffering)),
      e.completed.listen(only(_completed)),
      e.position.listen(only(_position)),
      e.duration.listen(only(_duration)),
      e.tracks.listen(only(_tracks)),
      e.errors.listen((msg) {
        if (active.value != kind) return;
        if (kind == EngineKind.av && !_avPlayed && !_fellBack && _url != null) {
          _fellBack = true;
          unawaited(_switchTo(EngineKind.mpv, _url!, _start));
          return;
        }
        if (!_errors.isClosed) _errors.add(msg);
      }),
    ]);
    return e;
  }

  Future<void> _switchTo(EngineKind kind, String url, Duration start) async {
    final previous = _current;
    final next = kind == EngineKind.av ? av : mpv;
    if (previous != null && previous != next) await previous.stop();
    active.value = kind;
    await next.open(url, start: start);
  }

  @override
  Future<void> open(String url, {Duration start = Duration.zero}) {
    _url = url;
    _start = start;
    _avPlayed = false;
    _fellBack = false;
    final kind = EngineSelector.prefersAvPlayer(url)
        ? EngineKind.av
        : EngineKind.mpv;
    return _switchTo(kind, url, start);
  }

  /// PiP só existe no AVPlayer.
  bool get canPip => active.value == EngineKind.av;
  Future<void> togglePip() async {
    if (canPip) await av.togglePip();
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
  Future<void> playOrPause() async => _current?.playOrPause();
  @override
  Future<void> seek(Duration position) async => _current?.seek(position);
  @override
  Future<void> selectAudio(String id) async => _current?.selectAudio(id);
  @override
  Future<void> selectSubtitle(String? id) async => _current?.selectSubtitle(id);
  @override
  Future<void> stop() async => _current?.stop();

  @override
  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _av?.dispose();
    await _mpv?.dispose();
    active.dispose();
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
