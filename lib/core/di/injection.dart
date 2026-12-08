import 'dart:io';

import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/account/data/datasources/account_local_datasource.dart';
import '../../features/account/data/datasources/account_remote_datasource.dart';
import '../../features/account/data/datasources/funplay_remote_datasource.dart';
import '../../features/account/domain/repositories/funplay_gateway.dart';
import '../../features/account/domain/usecases/sync_funplay.dart';
import '../../features/account/data/repositories/account_repository_impl.dart';
import '../../features/account/domain/repositories/account_repository.dart';
import '../../features/account/domain/usecases/account_usecases.dart';
import '../../features/account/presentation/bloc/playlists_bloc.dart';
import '../../features/catalog/data/datasources/catalog_local_datasource.dart';
import '../../features/catalog/data/datasources/external_epg_datasource.dart';
import '../../features/catalog/data/datasources/m3u_remote_datasource.dart';
import '../../features/catalog/data/datasources/xtream_remote_datasource.dart';
import '../../features/catalog/data/repositories/catalog_repository_impl.dart';
import '../../features/catalog/domain/repositories/catalog_repository.dart';
import '../../features/catalog/domain/services/stream_url_builder.dart';
import '../../features/catalog/domain/usecases/catalog_usecases.dart';
import '../../features/catalog/presentation/bloc/detail/detail_bloc.dart';
import '../../features/catalog/presentation/bloc/live/live_tv_bloc.dart';
import '../../features/catalog/presentation/bloc/vod/vod_bloc.dart';
import '../../features/highlights/data/highlights_repository.dart';
import '../../features/home/presentation/bloc/home_bloc.dart';
import '../../features/library/data/repositories/library_repository_impl.dart';
import '../../features/library/domain/repositories/library_repository.dart';
import '../../features/library/domain/usecases/library_usecases.dart';
import '../../features/library/presentation/bloc/settings_bloc.dart';
import '../../features/player/data/engine/av_player_engine.dart';
import '../../features/player/data/engine/hybrid_engine.dart';
import '../../features/player/data/engine/media_kit_engine.dart';
import '../../features/player/domain/services/media_engine.dart';
import '../../features/player/domain/services/playback_request_factory.dart';
import '../../features/player/presentation/bloc/player_bloc.dart';
import '../network/http_client.dart';

final getIt = GetIt.instance;

Future<void> configureDependencies() async {
  // Externos
  final prefs = await SharedPreferences.getInstance();
  getIt
    ..registerSingleton<SharedPreferences>(prefs)
    ..registerLazySingleton<http.Client>(http.Client.new)
    ..registerLazySingleton<HttpClient>(() => HttpClientImpl(getIt()));

  _account();
  _catalog();
  _library();
  _player();

  getIt
    ..registerFactory(() => HomeBloc(getIt(), getIt(), getIt()))
    ..registerLazySingleton(() => HighlightsRepository(getIt(), getIt(), getIt()));
}

void _account() {
  getIt
    ..registerLazySingleton<AccountLocalDataSource>(
      () => AccountLocalDataSourceImpl(getIt()),
    )
    ..registerLazySingleton<AccountRemoteDataSource>(
      () => AccountRemoteDataSourceImpl(getIt()),
    )
    ..registerLazySingleton<AccountRepository>(
      () => AccountRepositoryImpl(getIt(), getIt()),
    )
    ..registerLazySingleton(() => GetAccounts(getIt()))
    ..registerLazySingleton(() => GetSelectedAccount(getIt()))
    ..registerLazySingleton(() => SelectAccount(getIt()))
    ..registerLazySingleton(() => RemoveAccount(getIt()))
    ..registerLazySingleton(() => ValidateAccount(getIt()))
    ..registerLazySingleton(() => AddAccount(getIt()))
    ..registerLazySingleton<FunPlayLocalDataSource>(
      () => FunPlayLocalDataSourceImpl(getIt()),
    )
    ..registerLazySingleton<FunPlayRemoteDataSource>(
      () => FunPlayRemoteDataSourceImpl(getIt()),
    )
    ..registerLazySingleton(() => SyncFunPlay(getIt(), getIt(), getIt()))
    ..registerFactory(
      () => PlaylistsBloc(
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
      ),
    );
}

void _catalog() {
  getIt
    ..registerLazySingleton<XtreamRemoteDataSource>(
      () => XtreamRemoteDataSourceImpl(getIt()),
    )
    ..registerLazySingleton<M3uRemoteDataSource>(
      () => M3uRemoteDataSourceImpl(getIt()),
    )
    ..registerLazySingleton<CatalogLocalDataSource>(
      () => CatalogLocalDataSourceImpl(getApplicationSupportDirectory),
    )
    ..registerLazySingleton<ExternalEpgDataSource>(
      () => ExternalEpgDataSourceImpl(getIt(), getIt()),
    )
    ..registerLazySingleton<CatalogRepository>(
      () => CatalogRepositoryImpl(getIt(), getIt(), getIt(), externalEpg: getIt()),
    )
    ..registerLazySingleton(() => const StreamUrlBuilder())
    ..registerLazySingleton(() => GetCategories(getIt()))
    ..registerLazySingleton(() => GetChannels(getIt()))
    ..registerLazySingleton(() => GetVodItems(getIt()))
    ..registerLazySingleton(() => GetMovieDetail(getIt()))
    ..registerLazySingleton(() => GetSeriesDetail(getIt()))
    ..registerLazySingleton(() => GetChannelEpg(getIt()))
    ..registerLazySingleton(() => InvalidateCatalog(getIt()))
    ..registerFactory(
      () => LiveTvBloc(
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
      ),
    )
    ..registerFactory(
      () => VodBloc(
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
      ),
    )
    ..registerLazySingleton(() => PlaybackRequestFactory(getIt()))
    ..registerFactory(
      () => DetailBloc(getIt(), getIt(), getIt(), getIt(), getIt(), getIt()),
    );
}

void _library() {
  getIt
    ..registerLazySingleton<LibraryRepository>(
      () => LibraryRepositoryImpl(getIt()),
    )
    ..registerLazySingleton(() => ToggleFavorite(getIt()))
    ..registerLazySingleton(() => GetFavorites(getIt()))
    ..registerLazySingleton(() => GetProgress(getIt()))
    ..registerLazySingleton(() => SaveProgress(getIt()))
    ..registerLazySingleton(() => GetContinueWatching(getIt()))
    ..registerLazySingleton(() => GetSettings(getIt()))
    ..registerLazySingleton(() => SaveSettings(getIt()))
    ..registerLazySingleton(() => GetCategoryPrefs(getIt()))
    ..registerLazySingleton(() => SaveCategoryPrefs(getIt()))
    ..registerLazySingleton(() => const IsCategoryLocked())
    ..registerLazySingleton(() => ClearAccountData(getIt()))
    ..registerFactory(
      () => SettingsBloc(
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
        getIt(),
      ),
    );
}

void _player() {
  getIt
    // Uma engine por tela: cada página dona do vídeo resolve a sua.
    ..registerFactory<MediaKitEngine>(MediaKitEngine.new)
    // iPhone: AVPlayer (AirPlay, PiP) com media_kit de reserva.
    ..registerFactory<MediaEngine>(
      () => Platform.isIOS
          ? HybridEngine(AvPlayerEngine.new, () => getIt<MediaKitEngine>())
          : getIt<MediaKitEngine>(),
    )
    ..registerFactoryParam<PlayerBloc, MediaEngine, void>(
      (engine, _) => PlayerBloc(engine, getIt()),
    );
}
