part of 'settings_bloc.dart';

class SettingsState extends Equatable {
  const SettingsState({
    this.account,
    this.settings = const AppSettings(),
    this.prefs = const CategoryPrefs(),
    this.categoriesType = ContentType.live,
    this.categories = const [],
    this.loadingCategories = false,
    this.message,
  });

  final PlaylistAccount? account;
  final AppSettings settings;
  final CategoryPrefs prefs;
  final ContentType categoriesType;
  final List<Category> categories;
  final bool loadingCategories;
  final String? message;

  SettingsState copyWith({
    AppSettings? settings,
    CategoryPrefs? prefs,
    ContentType? categoriesType,
    List<Category>? categories,
    bool? loadingCategories,
    String? Function()? message,
  }) =>
      SettingsState(
        account: account,
        settings: settings ?? this.settings,
        prefs: prefs ?? this.prefs,
        categoriesType: categoriesType ?? this.categoriesType,
        categories: categories ?? this.categories,
        loadingCategories: loadingCategories ?? this.loadingCategories,
        // Mensagem é consumida uma vez: não propaga entre estados.
        message: message?.call(),
      );

  @override
  List<Object?> get props =>
      [account, settings, prefs, categoriesType, categories, loadingCategories, message];
}
