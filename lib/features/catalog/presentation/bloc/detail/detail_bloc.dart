import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/utils/result.dart';
import '../../../../account/domain/entities/playlist_account.dart';
import '../../../../library/domain/entities/watch_progress.dart';
import '../../../../library/domain/usecases/library_usecases.dart';
import '../../../../player/domain/entities/playback.dart';
import '../../../../player/domain/services/playback_request_factory.dart';
import '../../../domain/entities/content_type.dart';
import '../../../domain/entities/vod_detail.dart';
import '../../../domain/entities/vod_item.dart';
import '../../../domain/usecases/catalog_usecases.dart';

part 'detail_event.dart';
part 'detail_state.dart';

class DetailBloc extends Bloc<DetailEvent, DetailState> {
  DetailBloc(
    this._getMovie,
    this._getSeries,
    this._getProgress,
    this._getFavorites,
    this._toggleFavorite,
    this._playback,
  ) : super(const DetailState()) {
    on<DetailStarted>(_onStarted);
    on<DetailSeasonSelected>(
      (e, emit) => emit(state.copyWith(selectedSeason: e.season)),
    );
    on<DetailFavoriteToggled>(_onFavorite);
    on<DetailProgressRefreshed>((_, emit) => emit(_withProgress(state)));
  }

  final GetMovieDetail _getMovie;
  final GetSeriesDetail _getSeries;
  final GetProgress _getProgress;
  final GetFavorites _getFavorites;
  final ToggleFavorite _toggleFavorite;
  final PlaybackRequestFactory _playback;

  PlaylistAccount? _account;

  Future<void> _onStarted(DetailStarted e, Emitter<DetailState> emit) async {
    _account = e.account;
    final item = e.item;
    final isFavorite = _getFavorites(e.account.id, item.type).contains(item.id);
    emit(DetailState(status: DetailStatus.loading, item: item, isFavorite: isFavorite));

    if (item.type == ContentType.movie) {
      final result = await _getMovie(ItemParams(e.account, item));
      emit(switch (result) {
        Success(:final value) =>
          _withProgress(state.copyWith(status: DetailStatus.ready, movie: value)),
        Error(:final failure) => state.copyWith(status: DetailStatus.error, error: failure.message),
      });
      return;
    }

    final result = await _getSeries(ItemParams(e.account, item));
    switch (result) {
      case Success(:final value):
        final withProgress = _withProgress(state.copyWith(status: DetailStatus.ready, series: value));
        // Abre na temporada do episódio para retomar, ou na primeira.
        final resume = withProgress.resumeEpisode;
        emit(withProgress.copyWith(
          selectedSeason: resume?.season ?? value.seasons.firstOrNull?.number,
        ));
      case Error(:final failure):
        emit(state.copyWith(status: DetailStatus.error, error: failure.message));
    }
  }

  DetailState _withProgress(DetailState s) {
    final account = _account;
    final item = s.item;
    if (account == null || item == null) return s;

    if (s.movie != null) {
      return s.copyWith(
        movieProgress: () => _getProgress(account.id, WatchProgress.movieKey(item.id)),
      );
    }
    final series = s.series;
    if (series == null) return s;
    return s.copyWith(
      episodeProgress: {
        for (final ep in series.allEpisodes)
          if (_getProgress(account.id, WatchProgress.episodeKey(item.id, ep.season, ep.number))
              case final WatchProgress p)
            ep.id: p,
      },
    );
  }

  Future<void> _onFavorite(DetailFavoriteToggled e, Emitter<DetailState> emit) async {
    final account = _account;
    final item = state.item;
    if (account == null || item == null) return;
    final added = await _toggleFavorite(account.id, item.type, item.id);
    emit(state.copyWith(isFavorite: added));
  }

  // --- Montagem dos pedidos de reprodução ---

  PlaybackRequest? movieRequest({required bool resume}) {
    final account = _account;
    final movie = state.movie;
    if (account == null || movie == null) return null;
    final p = state.movieProgress;
    return _playback.forMovie(
      account,
      movie.item,
      movie,
      startAt: resume && p != null && p.isResumable ? p.position : Duration.zero,
    );
  }

  PlaybackRequest? episodeRequest(Episode episode, {required bool resume}) {
    final account = _account;
    final series = state.series;
    if (account == null || series == null) return null;
    final index = series.allEpisodes.indexWhere((e) => e.id == episode.id);
    final p = state.episodeProgress[episode.id];
    return _playback.forSeries(
      account,
      series.item,
      series,
      index,
      startAt: resume && p != null && p.isResumable ? p.position : Duration.zero,
    );
  }
}
