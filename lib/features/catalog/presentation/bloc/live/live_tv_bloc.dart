import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/utils/result.dart';
import '../../../../account/domain/entities/playlist_account.dart';
import '../../../../library/domain/entities/app_settings.dart';
import '../../../../library/domain/usecases/library_usecases.dart';
import '../../../../player/domain/entities/playback.dart';
import '../../../../player/domain/services/playback_request_factory.dart';
import '../../../domain/entities/category.dart';
import '../../../domain/entities/channel.dart';
import '../../../domain/entities/content_type.dart';
import '../../../domain/entities/epg_program.dart';
import '../../../domain/usecases/catalog_usecases.dart';

part 'live_tv_event.dart';
part 'live_tv_state.dart';

class LiveTvBloc extends Bloc<LiveTvEvent, LiveTvState> {
  LiveTvBloc(
    this._getCategories,
    this._getChannels,
    this._getEpg,
    this._getFavorites,
    this._toggleFavorite,
    this._getCategoryPrefs,
    this._isLocked,
    this._getSettings,
    this._playback,
  ) : super(const LiveTvState()) {
    on<LiveTvStarted>(_onStarted);
    on<LiveCategorySelected>(_onCategorySelected);
    on<LiveCategoryUnlocked>(_onCategoryUnlocked);
    on<LiveChannelFocused>(_onChannelFocused);
    on<LiveFavoriteToggled>(_onFavoriteToggled);
    on<LiveSearchChanged>(_onSearch);
  }

  final GetCategories _getCategories;
  final GetChannels _getChannels;
  final GetChannelEpg _getEpg;
  final GetFavorites _getFavorites;
  final ToggleFavorite _toggleFavorite;
  final GetCategoryPrefs _getCategoryPrefs;
  final IsCategoryLocked _isLocked;
  final GetSettings _getSettings;
  final PlaybackRequestFactory _playback;

  PlaylistAccount? _account;

  static const allId = '__all__';
  static const favoritesId = '__fav__';

  Future<void> _onStarted(LiveTvStarted e, Emitter<LiveTvState> emit) async {
    _account = e.account;
    emit(const LiveTvState(status: LiveTvStatus.loading));

    final cats = await _getCategories(CatalogParams(e.account, ContentType.live));
    final chans = await _getChannels(e.account);
    if (chans case Error(:final failure)) {
      emit(LiveTvState(status: LiveTvStatus.error, error: failure.message));
      return;
    }
    final channels = (chans as Success<List<Channel>>).value;
    final categories = switch (cats) {
      Success(:final value) => value,
      Error() => <Category>[],
    };

    final prefs = _getCategoryPrefs(e.account.id);
    final visibleCats = categories
        .where((c) => !prefs.hidden.contains(CategoryPrefs.keyOf(ContentType.live, c.id)))
        .toList();
    final locked = {
      for (final c in visibleCats)
        if (_isLocked(prefs, ContentType.live, c)) c.id,
    };
    final hidden = {
      for (final c in categories)
        if (prefs.hidden.contains(CategoryPrefs.keyOf(ContentType.live, c.id))) c.id,
    };

    final next = LiveTvState(
      status: LiveTvStatus.ready,
      categories: visibleCats,
      channels: channels.where((c) => !hidden.contains(c.categoryId)).toList(),
      favorites: _getFavorites(e.account.id, ContentType.live),
      lockedCategoryIds: locked,
      selectedCategoryId: allId,
    );
    emit(next.copyWith(visible: _filter(next)));
  }

  /// Canais visíveis para a categoria/busca atual, sem categorias bloqueadas.
  List<Channel> _filter(LiveTvState s) {
    bool allowed(Channel c) =>
        !s.lockedCategoryIds.contains(c.categoryId) || s.unlockedCategoryIds.contains(c.categoryId);

    Iterable<Channel> list = switch (s.selectedCategoryId) {
      allId => s.channels.where(allowed),
      favoritesId => s.channels.where((c) => s.favorites.contains(c.id)).where(allowed),
      final id => s.channels.where((c) => c.categoryId == id),
    };
    final q = s.query.trim().toLowerCase();
    if (q.isNotEmpty) list = list.where((c) => c.name.toLowerCase().contains(q));
    return list.toList();
  }

  void _onCategorySelected(LiveCategorySelected e, Emitter<LiveTvState> emit) {
    final next = state.copyWith(selectedCategoryId: e.id);
    emit(next.copyWith(visible: _filter(next)));
  }

  void _onCategoryUnlocked(LiveCategoryUnlocked e, Emitter<LiveTvState> emit) {
    final next = state.copyWith(
      unlockedCategoryIds: {...state.unlockedCategoryIds, e.id},
      selectedCategoryId: e.id,
    );
    emit(next.copyWith(visible: _filter(next)));
  }

  Future<void> _onChannelFocused(LiveChannelFocused e, Emitter<LiveTvState> emit) async {
    final account = _account;
    if (account == null || state.focusedChannel?.id == e.channel.id) return;
    emit(state.copyWith(
      focusedChannel: () => e.channel,
      epg: const [],
      epgLoading: account.isXtream,
    ));
    if (!account.isXtream) return;

    final result = await _getEpg(ItemParams(account, e.channel));
    // Ignora respostas de um canal que já perdeu o foco.
    if (state.focusedChannel?.id != e.channel.id) return;
    emit(state.copyWith(
      epgLoading: false,
      epg: switch (result) {
        Success(:final value) => value,
        Error() => const [],
      },
    ));
  }

  Future<void> _onFavoriteToggled(LiveFavoriteToggled e, Emitter<LiveTvState> emit) async {
    final account = _account;
    if (account == null) return;
    await _toggleFavorite(account.id, ContentType.live, e.channel.id);
    final next = state.copyWith(favorites: _getFavorites(account.id, ContentType.live));
    emit(next.copyWith(visible: _filter(next)));
  }

  void _onSearch(LiveSearchChanged e, Emitter<LiveTvState> emit) {
    final next = state.copyWith(query: e.query);
    emit(next.copyWith(visible: _filter(next)));
  }

  // --- Consultas sem efeito de estado, usadas pela tela ---

  bool isCategoryLocked(String id) =>
      state.lockedCategoryIds.contains(id) && !state.unlockedCategoryIds.contains(id);

  bool validatePin(String pin) => _getSettings().pinCode == pin;

  /// Reprodução em tela cheia com zapping dentro da lista visível.
  PlaybackRequest? playbackFor(Channel channel) {
    final account = _account;
    if (account == null) return null;
    final list = state.visible;
    final index = list.indexWhere((c) => c.id == channel.id);
    return _playback.forChannels(
      account,
      index < 0 ? [channel] : list,
      index < 0 ? 0 : index,
      _getSettings().streamFormat,
    );
  }

  PlaybackRequest? catchupFor(Channel channel, EpgProgram program) {
    final account = _account;
    if (account == null || !account.isXtream) return null;
    return _playback.forCatchup(account, channel, program);
  }
}
