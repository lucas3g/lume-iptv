part of 'player_bloc.dart';

sealed class PlayerEvent {
  const PlayerEvent();
}

class PlayerStarted extends PlayerEvent {
  const PlayerStarted(this.request);

  final PlaybackRequest request;
}

class PlayerTogglePlay extends PlayerEvent {
  const PlayerTogglePlay();
}

class PlayerSeekBy extends PlayerEvent {
  const PlayerSeekBy(this.offset);

  final Duration offset;
}

class PlayerSeekTo extends PlayerEvent {
  const PlayerSeekTo(this.position);

  final Duration position;
}

/// +1 próximo / -1 anterior (canal ou episódio).
class PlayerItemStepped extends PlayerEvent {
  const PlayerItemStepped(this.delta);

  final int delta;
}

class PlayerAudioSelected extends PlayerEvent {
  const PlayerAudioSelected(this.trackId);

  final String trackId;
}

class PlayerSubtitleSelected extends PlayerEvent {
  const PlayerSubtitleSelected(this.trackId);

  final String? trackId;
}

class PlayerNextCancelled extends PlayerEvent {
  const PlayerNextCancelled();
}

class PlayerStopped extends PlayerEvent {
  const PlayerStopped();
}

class _PositionChanged extends PlayerEvent {
  const _PositionChanged(this.position);

  final Duration position;
}

class _DurationChanged extends PlayerEvent {
  const _DurationChanged(this.duration);

  final Duration duration;
}

class _PlayingChanged extends PlayerEvent {
  const _PlayingChanged(this.playing);

  final bool playing;
}

class _BufferingChanged extends PlayerEvent {
  const _BufferingChanged(this.buffering);

  final bool buffering;
}

class _Completed extends PlayerEvent {
  const _Completed();
}

class _ErrorOccurred extends PlayerEvent {
  const _ErrorOccurred(this.message);

  final String message;
}

class _TracksChanged extends PlayerEvent {
  const _TracksChanged(this.tracks);

  final MediaTracks tracks;
}
