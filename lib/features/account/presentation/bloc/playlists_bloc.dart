import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/result.dart';
import '../../../catalog/domain/usecases/catalog_usecases.dart';
import '../../domain/entities/playlist_account.dart';
import '../../domain/usecases/account_usecases.dart';
import '../../domain/usecases/sync_funplay.dart';

part 'playlists_event.dart';
part 'playlists_state.dart';

class PlaylistsBloc extends Bloc<PlaylistsEvent, PlaylistsState> {
  PlaylistsBloc(
    this._getAccounts,
    this._getSelected,
    this._addAccount,
    this._removeAccount,
    this._selectAccount,
    this._invalidate,
    this._syncFunPlay,
  ) : super(const PlaylistsState()) {
    on<PlaylistsStarted>(_onStarted);
    on<PlaylistAddRequested>(_onAdd);
    on<PlaylistRemoveRequested>(_onRemove);
    on<PlaylistSelectRequested>(_onSelect);
    on<FunPlaySyncRequested>(_onSync);
  }

  final GetAccounts _getAccounts;
  final GetSelectedAccount _getSelected;
  final AddAccount _addAccount;
  final RemoveAccount _removeAccount;
  final SelectAccount _selectAccount;
  final InvalidateCatalog _invalidate;
  final SyncFunPlay _syncFunPlay;

  Future<void> _reload(Emitter<PlaylistsState> emit) async {
    final accounts = await _getAccounts(const NoParams());
    final selected = await _getSelected(const NoParams());
    emit(
      state.copyWith(
        status: PlaylistsStatus.ready,
        accounts: switch (accounts) {
          Success(:final value) => value,
          Error() => const [],
        },
        selectedId: () => switch (selected) {
          Success(:final value) => value?.id,
          Error() => null,
        },
      ),
    );
  }

  Future<void> _onStarted(
    PlaylistsStarted e,
    Emitter<PlaylistsState> emit,
  ) async {
    emit(state.copyWith(status: PlaylistsStatus.loading));
    await _reload(emit);
  }

  Future<void> _onAdd(
    PlaylistAddRequested e,
    Emitter<PlaylistsState> emit,
  ) async {
    emit(state.copyWith(submitting: true, message: () => null));
    final result = await _addAccount(e.account);
    switch (result) {
      case Success(:final value):
        await _invalidate(value.id);
        await _reload(emit);
        emit(
          state.copyWith(
            submitting: false,
            added: state.added + 1,
            message: () => 'Playlist adicionada',
          ),
        );
      case Error(:final failure):
        emit(state.copyWith(submitting: false, message: () => failure.message));
    }
  }

  Future<void> _onRemove(
    PlaylistRemoveRequested e,
    Emitter<PlaylistsState> emit,
  ) async {
    final result = await _removeAccount(e.id);
    await _invalidate(e.id);
    if (result case Error(:final failure)) {
      emit(state.copyWith(message: () => failure.message));
    }
    await _reload(emit);
  }

  Future<void> _onSelect(
    PlaylistSelectRequested e,
    Emitter<PlaylistsState> emit,
  ) async {
    await _selectAccount(e.id);
    await _reload(emit);
  }

  Future<void> _onSync(
    FunPlaySyncRequested e,
    Emitter<PlaylistsState> emit,
  ) async {
    emit(state.copyWith(submitting: true, message: () => null));
    final result = await _syncFunPlay(e.mac);
    switch (result) {
      case Success(:final value):
        await _reload(emit);
        if (value.imported == 0) {
          emit(
            state.copyWith(
              submitting: false,
              message: () => value.payed
                  ? 'A conta desse MAC está paga, mas o Fun Play não devolveu playlists. '
                        'A lista é vinculada pelo vendedor a esse MAC.'
                  : 'Esse MAC é uma conta de teste, sem playlists. '
                        'No Fun Play do aparelho que você pagou, abra as '
                        'informações da conta e copie o MAC que aparece lá.',
            ),
          );
          return;
        }
        emit(
          state.copyWith(
            submitting: false,
            added: state.added + 1,
            message: () =>
                '${value.imported} playlist(s) importada(s) do Fun Play',
          ),
        );
      case Error(:final failure):
        emit(state.copyWith(submitting: false, message: () => failure.message));
    }
  }
}
