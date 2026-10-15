import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/result.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../catalog/domain/entities/category.dart';
import '../../../catalog/domain/entities/content_type.dart';
import '../../../catalog/domain/usecases/catalog_usecases.dart';
import '../../domain/entities/app_settings.dart';
import '../../domain/usecases/library_usecases.dart';

part 'settings_event.dart';
part 'settings_state.dart';

class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  SettingsBloc(
    this._getSettings,
    this._saveSettings,
    this._getCategoryPrefs,
    this._saveCategoryPrefs,
    this._getCategories,
    this._isLocked,
    this._clearData,
  ) : super(const SettingsState()) {
    on<SettingsStarted>(_onStarted);
    on<SettingsStreamFormatChanged>(_onFormat);
    on<SettingsPinChangeRequested>(_onPin);
    on<SettingsCategoriesRequested>(_onCategories);
    on<SettingsCategoryHiddenToggled>(_onHidden);
    on<SettingsCategoryLockToggled>(_onLock);
    on<SettingsDataCleared>(_onClear);
  }

  final GetSettings _getSettings;
  final SaveSettings _saveSettings;
  final GetCategoryPrefs _getCategoryPrefs;
  final SaveCategoryPrefs _saveCategoryPrefs;
  final GetCategories _getCategories;
  final IsCategoryLocked _isLocked;
  final ClearAccountData _clearData;

  void _onStarted(SettingsStarted e, Emitter<SettingsState> emit) {
    emit(SettingsState(
      account: e.account,
      settings: _getSettings(),
      prefs: e.account == null ? const CategoryPrefs() : _getCategoryPrefs(e.account!.id),
    ));
  }

  Future<void> _onFormat(SettingsStreamFormatChanged e, Emitter<SettingsState> emit) async {
    final updated = state.settings.copyWith(streamFormat: e.format);
    await _saveSettings(updated);
    emit(state.copyWith(settings: updated, message: () => 'Formato salvo'));
  }

  Future<void> _onPin(SettingsPinChangeRequested e, Emitter<SettingsState> emit) async {
    if (e.current != state.settings.pinCode) {
      emit(state.copyWith(message: () => 'PIN atual incorreto'));
      return;
    }
    if (!RegExp(r'^\d{4}$').hasMatch(e.next)) {
      emit(state.copyWith(message: () => 'O PIN deve ter 4 dígitos'));
      return;
    }
    final updated = state.settings.copyWith(pinCode: e.next);
    await _saveSettings(updated);
    emit(state.copyWith(settings: updated, message: () => 'PIN alterado'));
  }

  Future<void> _onCategories(SettingsCategoriesRequested e, Emitter<SettingsState> emit) async {
    final account = state.account;
    if (account == null) return;
    emit(state.copyWith(categoriesType: e.type, categories: const [], loadingCategories: true));
    final result = await _getCategories(CatalogParams(account, e.type));
    emit(state.copyWith(
      loadingCategories: false,
      categories: switch (result) {
        Success(:final value) => value,
        Error() => const [],
      },
      message: () => switch (result) {
        Success() => null,
        Error(:final failure) => failure.message,
      },
    ));
  }

  Future<void> _savePrefs(CategoryPrefs prefs, Emitter<SettingsState> emit) async {
    final account = state.account;
    if (account == null) return;
    await _saveCategoryPrefs(account.id, prefs);
    emit(state.copyWith(prefs: prefs));
  }

  Future<void> _onHidden(SettingsCategoryHiddenToggled e, Emitter<SettingsState> emit) async {
    final key = CategoryPrefs.keyOf(state.categoriesType, e.category.id);
    final hidden = {...state.prefs.hidden};
    if (!hidden.remove(key)) hidden.add(key);
    await _savePrefs(
      CategoryPrefs(hidden: hidden, locked: state.prefs.locked, unlockedAdult: state.prefs.unlockedAdult),
      emit,
    );
  }

  /// Exige PIN (validado na tela). Para categorias adultas, "desbloquear"
  /// significa registrar a exceção em [CategoryPrefs.unlockedAdult].
  Future<void> _onLock(SettingsCategoryLockToggled e, Emitter<SettingsState> emit) async {
    final key = CategoryPrefs.keyOf(state.categoriesType, e.category.id);
    final locked = {...state.prefs.locked};
    final unlockedAdult = {...state.prefs.unlockedAdult};
    final currentlyLocked = isLocked(e.category);

    if (currentlyLocked) {
      locked.remove(key);
      if (e.category.looksAdult) unlockedAdult.add(key);
    } else {
      locked.add(key);
      unlockedAdult.remove(key);
    }
    await _savePrefs(
      CategoryPrefs(hidden: state.prefs.hidden, locked: locked, unlockedAdult: unlockedAdult),
      emit,
    );
  }

  Future<void> _onClear(SettingsDataCleared e, Emitter<SettingsState> emit) async {
    final account = state.account;
    if (account == null) return;
    await _clearData(account.id, favorites: e.favorites, progress: e.progress);
    emit(state.copyWith(message: () => 'Dados apagados'));
  }

  // --- Consultas usadas pela tela ---

  bool isLocked(Category c) => _isLocked(state.prefs, state.categoriesType, c);

  bool isHidden(Category c) =>
      state.prefs.hidden.contains(CategoryPrefs.keyOf(state.categoriesType, c.id));

  bool validatePin(String pin) => state.settings.pinCode == pin;
}
