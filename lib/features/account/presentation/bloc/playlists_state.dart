part of 'playlists_bloc.dart';

enum PlaylistsStatus { loading, ready }

class PlaylistsState extends Equatable {
  const PlaylistsState({
    this.status = PlaylistsStatus.loading,
    this.accounts = const [],
    this.selectedId,
    this.submitting = false,
    this.message,
    this.added = 0,
  });

  final PlaylistsStatus status;
  final List<PlaylistAccount> accounts;
  final String? selectedId;
  final bool submitting;

  /// Mensagem para snackbar (sucesso ou erro).
  final String? message;

  /// Incrementa a cada adição bem-sucedida (a tela fecha o diálogo).
  final int added;

  PlaylistsState copyWith({
    PlaylistsStatus? status,
    List<PlaylistAccount>? accounts,
    String? Function()? selectedId,
    bool? submitting,
    String? Function()? message,
    int? added,
  }) => PlaylistsState(
    status: status ?? this.status,
    accounts: accounts ?? this.accounts,
    selectedId: selectedId != null ? selectedId() : this.selectedId,
    submitting: submitting ?? this.submitting,
    message: message != null ? message() : this.message,
    added: added ?? this.added,
  );

  @override
  List<Object?> get props => [
    status,
    accounts,
    selectedId,
    submitting,
    message,
    added,
  ];
}
