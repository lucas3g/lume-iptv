import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../library/domain/usecases/library_usecases.dart';
import '../../domain/entities/playback.dart';
import '../../domain/services/media_engine.dart';

part 'player_event.dart';
part 'player_state.dart';

class PlayerBloc extends Bloc<PlayerEvent, PlayerState> {
  PlayerBloc(this._engine, this._saveProgress) : super(const PlayerState()) {
    on<PlayerStarted>(_onStarted);
    on<PlayerTogglePlay>((_, _) => _engine.playOrPause());
    on<PlayerSeekBy>(_onSeekBy);
    on<PlayerSeekTo>((e, _) => _engine.seek(e.position));
    on<PlayerItemStepped>(_onStepped);
    on<PlayerAudioSelected>((e, _) => _engine.selectAudio(e.trackId));
    on<PlayerSubtitleSelected>((e, _) => _engine.selectSubtitle(e.trackId));
    on<PlayerNextCancelled>(_onNextCancelled);
    on<PlayerStopped>(_onStopped);
    on<_PositionChanged>(_onPosition);
    on<_DurationChanged>((e, emit) => emit(state.copyWith(duration: e.duration)));
    on<_PlayingChanged>((e, emit) {
      // Tocou de novo: zera as tentativas de reconexão.
      if (e.playing) _reconnects = 0;
      emit(state.copyWith(playing: e.playing, error: e.playing ? () => null : null));
    });
    on<_BufferingChanged>((e, emit) => emit(state.copyWith(buffering: e.buffering)));
    on<_TracksChanged>((e, emit) => emit(state.copyWith(tracks: e.tracks)));
    on<_Completed>(_onCompleted);
    on<_ErrorOccurred>(_onError);
  }

  final MediaEngine _engine;
  final SaveProgress _saveProgress;
  final _subs = <StreamSubscription<dynamic>>[];

  static const _nextWarning = Duration(seconds: 30);
  static const _saveEvery = Duration(seconds: 10);

  Duration _lastSaved = Duration.zero;
  bool _schemeRetried = false;
  int _reconnects = 0;
  static const _maxReconnects = 3;
  bool _nextCancelled = false;

  void _listen() {
    if (_subs.isNotEmpty) return;
    _subs.addAll([
      _engine.position.listen((v) => add(_PositionChanged(v))),
      _engine.duration.listen((v) => add(_DurationChanged(v))),
      _engine.playing.listen((v) => add(_PlayingChanged(v))),
      _engine.buffering.listen((v) => add(_BufferingChanged(v))),
      _engine.completed.where((v) => v).listen((_) => add(const _Completed())),
      _engine.errors.listen((v) => add(_ErrorOccurred(v))),
      _engine.tracks.listen((v) => add(_TracksChanged(v))),
    ]);
  }

  Future<void> _onStarted(PlayerStarted e, Emitter<PlayerState> emit) async {
    _listen();
    emit(PlayerState(request: e.request, index: e.request.index));
    await _openCurrent(start: e.request.startAt);
  }

  Future<void> _openCurrent({Duration start = Duration.zero, String? overrideUrl}) async {
    final item = state.current;
    if (item == null) return;
    _lastSaved = start;
    _nextCancelled = false;
    await _engine.open(overrideUrl ?? item.url, start: start);
  }

  Future<void> _onSeekBy(PlayerSeekBy e, Emitter<PlayerState> emit) async {
    if (state.isLive) return;
    var target = state.position + e.offset;
    if (target < Duration.zero) target = Duration.zero;
    if (state.duration > Duration.zero && target > state.duration) target = state.duration;
    await _engine.seek(target);
  }

  Future<void> _onStepped(PlayerItemStepped e, Emitter<PlayerState> emit) async {
    final next = state.index + e.delta;
    final items = state.request?.items ?? const [];
    if (next < 0 || next >= items.length) return;
    await _persistProgress();
    _schemeRetried = false;
    _reconnects = 0;
    emit(state.copyWith(
      index: next,
      position: Duration.zero,
      duration: Duration.zero,
      buffering: true,
      error: () => null,
      nextCountdown: () => null,
    ));
    await _openCurrent();
  }

  void _onNextCancelled(PlayerNextCancelled e, Emitter<PlayerState> emit) {
    _nextCancelled = true;
    emit(state.copyWith(nextCountdown: () => null));
  }

  Future<void> _onPosition(_PositionChanged e, Emitter<PlayerState> emit) async {
    int? countdown;
    if (!state.isLive && state.hasNext && !_nextCancelled && state.duration > Duration.zero) {
      final remaining = state.duration - e.position;
      if (remaining <= _nextWarning && remaining > Duration.zero) {
        countdown = remaining.inSeconds;
      }
    }
    emit(state.copyWith(position: e.position, nextCountdown: () => countdown));
    if ((e.position - _lastSaved).abs() >= _saveEvery) {
      _lastSaved = e.position;
      await _persistProgress();
    }
  }

  Future<void> _onCompleted(_Completed e, Emitter<PlayerState> emit) async {
    if (state.isLive) {
      // Stream ao vivo encerrou: reabre (comportamento do original).
      await _openCurrent();
      return;
    }
    await _persistProgress(finished: true);
    if (state.hasNext && !_nextCancelled) add(const PlayerItemStepped(1));
  }

  Future<void> _onError(_ErrorOccurred e, Emitter<PlayerState> emit) async {
    final url = state.current?.url;
    // Primeira falha: tenta trocando http ↔ https, como o app original.
    if (url != null && !_schemeRetried) {
      _schemeRetried = true;
      final alt = url.startsWith('https://')
          ? url.replaceFirst('https://', 'http://')
          : url.replaceFirst('http://', 'https://');
      await _openCurrent(start: state.position, overrideUrl: alt);
      return;
    }
    // Depois: reconecta como o launcher da TV — 3 vezes, esperando 1,2 s × n,
    // com `r=` na URL para não pegar resposta em cache. Ao vivo volta do
    // começo; filme e episódio, de onde estavam.
    if (url != null && _reconnects < _maxReconnects) {
      _reconnects++;
      final item = state.current;
      emit(state.copyWith(buffering: true));
      await Future<void>.delayed(Duration(milliseconds: 1200 * _reconnects));
      if (isClosed || state.current != item) return;
      final uri = Uri.parse(url);
      final busted = uri.replace(queryParameters: {
        ...uri.queryParameters,
        'r': '${DateTime.now().millisecondsSinceEpoch}',
      });
      await _openCurrent(
        start: state.isLive ? Duration.zero : state.position,
        overrideUrl: busted.toString(),
      );
      return;
    }
    emit(state.copyWith(
      buffering: false,
      error: () => 'Não foi possível reproduzir este conteúdo.\n${e.message}',
    ));
  }

  Future<void> _onStopped(PlayerStopped e, Emitter<PlayerState> emit) async {
    await _persistProgress();
    await _engine.stop();
  }

  Future<void> _persistProgress({bool finished = false}) async {
    final template = state.current?.progress;
    final accountId = state.request?.accountId;
    if (template == null || accountId == null || state.duration <= Duration.zero) return;
    await _saveProgress(
      accountId,
      template.copyWith(
        position: finished ? state.duration : state.position,
        duration: state.duration,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _persistProgress();
    for (final s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
