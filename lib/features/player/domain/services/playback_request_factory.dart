import '../../../account/domain/entities/playlist_account.dart';
import '../../../catalog/domain/entities/channel.dart';
import '../../../catalog/domain/entities/content_type.dart';
import '../../../catalog/domain/entities/epg_program.dart';
import '../../../catalog/domain/entities/vod_detail.dart';
import '../../../catalog/domain/entities/vod_item.dart';
import '../../../catalog/domain/services/stream_url_builder.dart';
import '../../../library/domain/entities/watch_progress.dart';
import '../entities/playback.dart';

/// Monta [PlaybackRequest] a partir das entidades de catálogo, resolvendo as
/// URLs pelo [StreamUrlBuilder] e preparando o "molde" de progresso. Isola os
/// blocs das regras de URL (SRP).
class PlaybackRequestFactory {
  const PlaybackRequestFactory(this._urls);

  final StreamUrlBuilder _urls;

  PlaybackRequest forChannels(
    PlaylistAccount account,
    List<Channel> channels,
    int index,
    StreamFormat format,
  ) {
    return PlaybackRequest(
      accountId: account.id,
      isLive: true,
      index: index,
      items: [
        for (final c in channels)
          PlaybackItem(
            title: '${c.num}. ${c.name}',
            url: _urls.live(account, c, format),
          ),
      ],
    );
  }

  /// Catch-up (timeshift) de um programa com arquivo.
  PlaybackRequest forCatchup(PlaylistAccount account, Channel channel, EpgProgram program) {
    return PlaybackRequest(
      accountId: account.id,
      items: [
        PlaybackItem(
          title: '${channel.name} — ${program.title}',
          url: _urls.catchup(account, channel, program),
        ),
      ],
    );
  }

  PlaybackRequest forMovie(
    PlaylistAccount account,
    VodItem movie,
    MovieDetail detail, {
    Duration startAt = Duration.zero,
  }) {
    final url = _urls.movie(account, movie, extension: detail.containerExtension);
    return PlaybackRequest(
      accountId: account.id,
      startAt: startAt,
      items: [
        PlaybackItem(
          title: movie.name,
          url: url,
          progress: WatchProgress(
            key: WatchProgress.movieKey(movie.id),
            type: ContentType.movie,
            itemId: movie.id,
            title: movie.name,
            poster: movie.poster,
            position: Duration.zero,
            duration: Duration.zero,
            updatedAt: DateTime.now(),
          ),
        ),
      ],
    );
  }

  PlaybackRequest forSeries(
    PlaylistAccount account,
    VodItem series,
    SeriesDetail detail,
    int startIndex, {
    Duration startAt = Duration.zero,
  }) {
    final episodes = detail.allEpisodes;
    return PlaybackRequest(
      accountId: account.id,
      index: startIndex.clamp(0, episodes.isEmpty ? 0 : episodes.length - 1),
      startAt: startAt,
      items: [
        for (final e in episodes)
          PlaybackItem(
            title: '${series.name} — ${e.label}',
            subtitle: e.title,
            url: _urls.episode(account, e),
            progress: WatchProgress(
              key: WatchProgress.episodeKey(series.id, e.season, e.number),
              type: ContentType.series,
              itemId: series.id,
              title: '${series.name} ${e.label}',
              poster: series.poster ?? e.image,
              position: Duration.zero,
              duration: Duration.zero,
              updatedAt: DateTime.now(),
              season: e.season,
              episode: e.number,
            ),
          ),
      ],
    );
  }
}
