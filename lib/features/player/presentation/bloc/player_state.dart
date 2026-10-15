part of 'player_bloc.dart';

class PlayerState extends Equatable {
  const PlayerState({
    this.request,
    this.index = 0,
    this.playing = false,
    this.buffering = true,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.tracks = const MediaTracks(),
    this.error,
    this.nextCountdown,
  });

  final PlaybackRequest? request;
  final int index;
  final bool playing;
  final bool buffering;
  final Duration position;
  final Duration duration;
  final MediaTracks tracks;
  final String? error;

  /// Segundos para iniciar o próximo episódio (nulo = sem aviso).
  final int? nextCountdown;

  PlaybackItem? get current {
    final items = request?.items;
    if (items == null || index < 0 || index >= items.length) return null;
    return items[index];
  }

  bool get isLive => request?.isLive ?? false;
  bool get hasNext => request != null && index < request!.items.length - 1;
  bool get hasPrevious => index > 0;

  PlayerState copyWith({
    PlaybackRequest? request,
    int? index,
    bool? playing,
    bool? buffering,
    Duration? position,
    Duration? duration,
    MediaTracks? tracks,
    String? Function()? error,
    int? Function()? nextCountdown,
  }) =>
      PlayerState(
        request: request ?? this.request,
        index: index ?? this.index,
        playing: playing ?? this.playing,
        buffering: buffering ?? this.buffering,
        position: position ?? this.position,
        duration: duration ?? this.duration,
        tracks: tracks ?? this.tracks,
        error: error != null ? error() : this.error,
        nextCountdown: nextCountdown != null ? nextCountdown() : this.nextCountdown,
      );

  @override
  List<Object?> get props =>
      [request, index, playing, buffering, position, duration, tracks, error, nextCountdown];
}
