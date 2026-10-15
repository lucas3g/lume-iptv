part of 'playlists_bloc.dart';

sealed class PlaylistsEvent {
  const PlaylistsEvent();
}

class PlaylistsStarted extends PlaylistsEvent {
  const PlaylistsStarted();
}

class PlaylistAddRequested extends PlaylistsEvent {
  const PlaylistAddRequested(this.account);

  final PlaylistAccount account;
}

class PlaylistRemoveRequested extends PlaylistsEvent {
  const PlaylistRemoveRequested(this.id);

  final String id;
}

class PlaylistSelectRequested extends PlaylistsEvent {
  const PlaylistSelectRequested(this.id);

  final String id;
}

class FunPlaySyncRequested extends PlaylistsEvent {
  const FunPlaySyncRequested(this.mac);

  /// MAC copiado do Fun Play no aparelho em que a conta foi ativada.
  final String mac;
}
