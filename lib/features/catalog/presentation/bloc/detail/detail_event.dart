part of 'detail_bloc.dart';

sealed class DetailEvent {
  const DetailEvent();
}

class DetailStarted extends DetailEvent {
  const DetailStarted(this.account, this.item);

  final PlaylistAccount account;
  final VodItem item;
}

class DetailSeasonSelected extends DetailEvent {
  const DetailSeasonSelected(this.season);

  final int season;
}

class DetailFavoriteToggled extends DetailEvent {
  const DetailFavoriteToggled();
}

/// Relê o progresso salvo (ao voltar do player).
class DetailProgressRefreshed extends DetailEvent {
  const DetailProgressRefreshed();
}
