import 'package:equatable/equatable.dart';

import '../../../library/domain/entities/watch_progress.dart';

/// Um item reproduzível. [progress] é o "molde" para salvar o andamento
/// (nulo para TV ao vivo).
class PlaybackItem extends Equatable {
  const PlaybackItem({
    required this.title,
    required this.url,
    this.subtitle,
    this.progress,
  });

  final String title;
  final String? subtitle;
  final String url;
  final WatchProgress? progress;

  @override
  List<Object?> get props => [title, url];
}

/// Pedido de reprodução: lista (canais da categoria ou episódios da série)
/// e índice inicial — permite zapping e "próximo episódio".
class PlaybackRequest extends Equatable {
  const PlaybackRequest({
    required this.accountId,
    required this.items,
    this.index = 0,
    this.isLive = false,
    this.startAt = Duration.zero,
  });

  final String accountId;
  final List<PlaybackItem> items;
  final int index;
  final bool isLive;
  final Duration startAt;

  @override
  List<Object?> get props => [accountId, items, index, isLive, startAt];
}

class MediaTrackInfo extends Equatable {
  const MediaTrackInfo({required this.id, required this.label});

  final String id;
  final String label;

  @override
  List<Object?> get props => [id, label];
}

class MediaTracks extends Equatable {
  const MediaTracks({
    this.audio = const [],
    this.subtitles = const [],
    this.selectedAudio,
    this.selectedSubtitle,
  });

  final List<MediaTrackInfo> audio;
  final List<MediaTrackInfo> subtitles;
  final String? selectedAudio;
  final String? selectedSubtitle;

  @override
  List<Object?> get props => [audio, subtitles, selectedAudio, selectedSubtitle];
}
