# IPTV Player

## Visão geral
Player IPTV desktop em Flutter (pacote `iptv_player`): cadastra listas (Xtream Codes via `player_api.php` ou URL M3U), navega por TV ao vivo com EPG, filmes e séries (VOD), e reproduz com media_kit.
Também sincroniza listas a partir do painel "Fun Play" (registro de dispositivo por MAC). Guarda favoritos, progresso ("continuar assistindo") e preferências por conta. Deduzido do código em `lib/` (README é o padrão do template).

## Stack e versões
- Flutter / Dart SDK `^3.13.2` (pubspec.yaml); sem `.fvmrc` (versão do Flutter: A preencher pelo Lucas)
- Plataformas: macOS, Windows, Linux (pastas `macos/`, `windows/`, `linux/`); janela via window_manager 0.5.2 (1440×860, mínimo 1024×640) só no desktop. iOS (`ios/`, iOS 15+, bundle `com.lucas.iptvPlayer`, time `6JL56VH9R5`)
- Reprodução: media_kit 1.2.6 + media_kit_video + media_kit_libs_video. No iPhone, `HybridEngine` (`features/player/data/engine/`): AVPlayer nativo (`ios/Runner/AvPlayerPlugin.swift`, dá AirPlay e PiP) para `.m3u8/.mp4/.m4v/.mov` e media_kit para o resto (`EngineSelector`); se o AVPlayer falhar antes de tocar, cai no media_kit
- Celular (lado menor < 600): `MobileShell` com abas Início · Ao vivo · Filmes · Séries · Ajustes; tablet/desktop seguem com `HomePage`
- Guia de fora: epg.pw (`external_epg_datasource.dart`, fuso +8 h corrigido) quando o painel não tem grade; logos de reserva em `assets/logos/` (vindas do launcher da TV, `lgtv/launcher/logos`)
- Destaques: TMDB "em alta" cruzado com a playlist (`features/highlights/`); chave em Ajustes › Destaques (shared_preferences `tmdb_key`)
- Estado: flutter_bloc 9.1.1 / bloc 9.2.1, equatable 3.0.0
- DI: get_it 9.3.0 com registro manual (sem injectable)
- Rede: http 1.6.0 (abstraído em `core/network/http_client.dart`); xml (EPG/XMLTV); cached_network_image (logos/pôsteres)
- Persistência: shared_preferences 2.5.6 e arquivos JSON em Application Support (path_provider). `sqflite` aparece só como dependência transitiva no pubspec.lock
- Lints: flutter_lints ^6.0.0
- Tema: apenas escuro (`AppTheme.dark`)

## Estrutura de pastas
- `lib/main.dart` / `lib/app.dart` — inicialização (MediaKit, window_manager, DI) e `MaterialApp` (Esc/Backspace voltam uma tela)
- `lib/core/` — `di/injection.dart` (registro manual no GetIt), `network/` (HttpClient), `error/` (exceptions/failures), `utils/result.dart` (`Result` = `Success`/`Error`), `usecase/`, `theme/`, `widgets/` (state views, PIN dialog, focusable tile, network logo)
- `lib/features/<feature>/` — Clean Architecture (`data/`, `domain/`, `presentation/` com `bloc/`, `pages/`, `widgets/`):
  - `account` — listas/contas, detecção de URL Xtream, sincronização Fun Play
  - `catalog` — categorias, canais, VOD, detalhes, EPG, parser M3U, cache local, `StreamUrlBuilder`
  - `library` — favoritos, progresso, ajustes
  - `player` — `MediaEngine` (interface) e `MediaKitEngine`, PlayerBloc
  - `home` — tela principal
- `test/` — `features/` (account, catalog, library, smoke de páginas) e `helpers/test_di.dart`

## Comandos
```bash
flutter pub get
flutter run -d macos        # ou -d windows / -d linux
flutter analyze
flutter test
python3 ferramentas/gerar_icone.py ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024.png   # ícone do Lume em 1024 px
```
Não há geração de código (build_runner) nem migrations.

## API / Backend
- API Delphi: Não se aplica
- Servidores IPTV do usuário (Xtream Codes): `GET {servidor}/player_api.php` com `username`, `password` e `action` na query (`lib/features/catalog/data/datasources/xtream_remote_datasource.dart`, `account_remote_datasource.dart`). Actions usadas: `get_live_categories`, `get_vod_categories`, `get_series_categories`, `get_live_streams`, `get_vod_streams`, `get_series`, `get_vod_info`, `get_series_info`, `get_simple_data_table`; sem `action` para dados da conta (`user_info`)
- Streams: URLs montadas em `StreamUrlBuilder` no padrão Xtream (`{servidor}/{tipo}/{usuario}/{senha}/{id}`)
- Listas M3U: `GET` da URL completa (`m3u_remote_datasource.dart` + `m3u_parser.dart`)
- Painel Fun Play (`lib/features/account/data/datasources/funplay_remote_datasource.dart`, regras em `domain/services/funplay_protocol.dart`; hosts em `FunPlayProtocol.apiHosts`, com fallback entre eles):
  - `POST /api/register_device` (JSON com mac, model, os_version, app_version) → token + playlists
  - `GET /api/playlist` com header `Authorization: <token>`
- Autenticação: Xtream por usuário/senha na query/URL; Fun Play por token de registro do dispositivo (salvo em SharedPreferences). Respostas 401/403 viram exceção em `HttpClientImpl`

## Convenções do código
- Clean Architecture por feature; datasources dependem da interface `HttpClient` (DIP); `XxxImpl` implementa `abstract interface class Xxx`
- Erros: datasources lançam exceptions (`core/error/exceptions.dart`), repositórios convertem em `Failure`; resultado tipado `Result<T>` próprio (sem dartz/fpdart)
- DI manual em `lib/core/di/injection.dart`: externos como singleton, datasources/repositórios como lazy singleton, BLoCs como factory (`PlayerBloc` via `registerFactoryParam` recebendo o `MediaEngine`)
- BLoC na UI: obtido com `getIt<XBloc>()` como campo do `State` da página (não usa `BlocProvider`/`context.read`)
- BLoCs com arquivos separados `*_bloc.dart`, `*_event.dart`, `*_state.dart`
- Imports relativos dentro de `lib/`
- Textos de UI em português
- Navegação por teclado/controle (widgets focáveis, atalhos de voltar)

## Banco de dados
Não há banco de dados.
- SharedPreferences: contas (`accounts`, `selected_account`), identidade Fun Play (`funplay_device_id`, `funplay_mac`, `funplay_token`), ajustes, favoritos, progresso e preferências de categoria por conta (`library_repository_impl.dart`)
- Cache do catálogo em arquivos JSON em `Application Support/catalog_cache/<conta>/` (`catalog_local_datasource.dart`, escrita atômica via `.tmp`)

## Deploy
iPhone: sempre em **release** — o debug no iOS só abre com o depurador conectado.
```bash
flutter build ios --release --dart-define=TMDB_KEY="$(python3 -c "import json;print(json.load(open('$HOME/Dev/Aplicativos/Engenheria Reversa/lgtv/config.json'))['tmdb_key'])")"   # chave do TMDB da TV; só preenche se Ajustes estiver vazio
xcrun devicectl device install app --device <UDID do iPhone> build/ios/iphoneos/Runner.app   # funciona por Wi-Fi; repetir se der "Connection reset"
```
O perfil de desenvolvimento vence (o atual, em 05/02/2027): depois disso, recompilar e reinstalar.

## Armadilhas conhecidas
A preencher pelo Lucas

## Regras para agentes
- O código da API em /Volumes/192.168.254.200/ELINFO/Gerenciador é somente leitura; alterações na API são feitas pelo Lucas no Windows
- Ao mudar chamadas de API no app, conferir o endpoint correspondente no código Delphi antes
- Não alterar arquivos .dfm/.fmx manualmente
- Não editar migrations já aplicadas; criar novas
- Nunca executar comandos contra bancos de produção
- Perguntar antes de qualquer comando destrutivo
