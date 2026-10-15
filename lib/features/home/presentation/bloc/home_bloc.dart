import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/usecase/usecase.dart';
import '../../../../core/utils/result.dart';
import '../../../account/domain/entities/account_info.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../account/domain/usecases/account_usecases.dart';
import '../../../catalog/domain/usecases/catalog_usecases.dart';

part 'home_event.dart';
part 'home_state.dart';

/// Sessão do menu principal: conta selecionada e status da assinatura.
class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc(this._getSelected, this._validate, this._invalidate) : super(const HomeState()) {
    on<HomeStarted>(_onStarted);
    on<HomeReloadRequested>(_onReload);
  }

  final GetSelectedAccount _getSelected;
  final ValidateAccount _validate;
  final InvalidateCatalog _invalidate;

  Future<void> _onStarted(HomeStarted e, Emitter<HomeState> emit) async {
    emit(state.copyWith(status: HomeStatus.loading));
    final selected = await _getSelected(const NoParams());
    final account = switch (selected) {
      Success(:final value) => value,
      Error() => null,
    };
    if (account == null) {
      emit(const HomeState(status: HomeStatus.noAccount));
      return;
    }
    emit(HomeState(status: HomeStatus.ready, account: account));

    // Status da assinatura não bloqueia o menu; é só informativo.
    final info = await _validate(account);
    emit(switch (info) {
      Success(:final value) => state.copyWith(info: () => value, infoError: () => null),
      Error(:final failure) => state.copyWith(infoError: () => failure.message),
    });
  }

  Future<void> _onReload(HomeReloadRequested e, Emitter<HomeState> emit) async {
    final account = state.account;
    if (account != null) await _invalidate(account.id);
    add(const HomeStarted());
  }
}
