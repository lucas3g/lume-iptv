part of 'home_bloc.dart';

sealed class HomeEvent {
  const HomeEvent();
}

class HomeStarted extends HomeEvent {
  const HomeStarted();
}

/// Limpa o cache do catálogo e recarrega a conta (botão "Recarregar").
class HomeReloadRequested extends HomeEvent {
  const HomeReloadRequested();
}
