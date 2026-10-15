part of 'vod_bloc.dart';

sealed class VodEvent {
  const VodEvent();
}

class VodStarted extends VodEvent {
  const VodStarted(this.account, this.type);

  final PlaylistAccount account;
  final ContentType type;
}

class VodCategorySelected extends VodEvent {
  const VodCategorySelected(this.id);

  final String id;
}

class VodCategoryUnlocked extends VodEvent {
  const VodCategoryUnlocked(this.id);

  final String id;
}

class VodSearchChanged extends VodEvent {
  const VodSearchChanged(this.query);

  final String query;
}

/// Alterna a ordenação: padrão → A-Z → Z-A.
class VodSortToggled extends VodEvent {
  const VodSortToggled();
}

class VodFavoriteToggled extends VodEvent {
  const VodFavoriteToggled(this.item);

  final VodItem item;
}

/// Recarrega favoritos e "continuar assistindo" (ao voltar dos detalhes).
class VodLibraryRefreshed extends VodEvent {
  const VodLibraryRefreshed();
}
