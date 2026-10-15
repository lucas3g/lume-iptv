part of 'settings_bloc.dart';

sealed class SettingsEvent {
  const SettingsEvent();
}

class SettingsStarted extends SettingsEvent {
  const SettingsStarted(this.account);

  final PlaylistAccount? account;
}

class SettingsStreamFormatChanged extends SettingsEvent {
  const SettingsStreamFormatChanged(this.format);

  final StreamFormat format;
}

class SettingsPinChangeRequested extends SettingsEvent {
  const SettingsPinChangeRequested({required this.current, required this.next});

  final String current;
  final String next;
}

class SettingsCategoriesRequested extends SettingsEvent {
  const SettingsCategoriesRequested(this.type);

  final ContentType type;
}

class SettingsCategoryHiddenToggled extends SettingsEvent {
  const SettingsCategoryHiddenToggled(this.category);

  final Category category;
}

class SettingsCategoryLockToggled extends SettingsEvent {
  const SettingsCategoryLockToggled(this.category);

  final Category category;
}

class SettingsDataCleared extends SettingsEvent {
  const SettingsDataCleared({this.favorites = true, this.progress = true});

  final bool favorites;
  final bool progress;
}
