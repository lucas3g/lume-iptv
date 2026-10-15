part of 'home_bloc.dart';

enum HomeStatus { loading, noAccount, ready }

class HomeState extends Equatable {
  const HomeState({
    this.status = HomeStatus.loading,
    this.account,
    this.info,
    this.infoError,
  });

  final HomeStatus status;
  final PlaylistAccount? account;
  final AccountInfo? info;
  final String? infoError;

  HomeState copyWith({
    HomeStatus? status,
    PlaylistAccount? account,
    AccountInfo? Function()? info,
    String? Function()? infoError,
  }) =>
      HomeState(
        status: status ?? this.status,
        account: account ?? this.account,
        info: info != null ? info() : this.info,
        infoError: infoError != null ? infoError() : this.infoError,
      );

  @override
  List<Object?> get props => [status, account, info, infoError];
}
