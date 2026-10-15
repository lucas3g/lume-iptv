part of 'live_tv_bloc.dart';

sealed class LiveTvEvent {
  const LiveTvEvent();
}

class LiveTvStarted extends LiveTvEvent {
  const LiveTvStarted(this.account);

  final PlaylistAccount account;
}

class LiveCategorySelected extends LiveTvEvent {
  const LiveCategorySelected(this.id);

  final String id;
}

/// Categoria liberada após PIN correto (vale até sair da tela).
class LiveCategoryUnlocked extends LiveTvEvent {
  const LiveCategoryUnlocked(this.id);

  final String id;
}

class LiveChannelFocused extends LiveTvEvent {
  const LiveChannelFocused(this.channel);

  final Channel channel;
}

class LiveFavoriteToggled extends LiveTvEvent {
  const LiveFavoriteToggled(this.channel);

  final Channel channel;
}

class LiveSearchChanged extends LiveTvEvent {
  const LiveSearchChanged(this.query);

  final String query;
}
