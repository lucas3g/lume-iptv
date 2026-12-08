import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/lume_mark.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../account/presentation/pages/playlists_page.dart';
import '../../../catalog/domain/entities/channel.dart';
import '../../../catalog/domain/entities/content_type.dart';
import '../../../catalog/domain/usecases/catalog_usecases.dart';
import '../../../catalog/presentation/pages/mobile_live_page.dart';
import '../../../catalog/presentation/pages/mobile_vod_page.dart';
import '../../../highlights/data/highlights_repository.dart';
import '../../../library/presentation/pages/settings_page.dart';
import '../../../player/domain/entities/playback.dart';
import '../../../player/domain/services/media_engine.dart';
import '../../../player/presentation/bloc/player_bloc.dart';
import '../../../player/presentation/pages/player_page.dart';
import '../bloc/home_bloc.dart';
import '../widgets/aurora_tab_bar.dart';
import '../widgets/live_mini_player.dart';
import 'home_tab.dart';

/// Celular: abas Início · Ao vivo · Filmes · Séries · Ajustes numa barra
/// flutuante. O canal ao vivo toca num mini player acima dela. As abas só são
/// montadas na primeira visita.
class MobileShell extends StatefulWidget {
  const MobileShell({super.key});

  @override
  State<MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends State<MobileShell> {
  final HomeBloc _bloc = getIt<HomeBloc>();
  final _homeKey = GlobalKey<HomeTabState>();
  int _tab = 0;
  final _visited = <int>{0};

  /// Muda ao recarregar as listas: as abas são montadas de novo.
  int _generation = 0;

  /// Mini player: criado no primeiro canal tocado.
  MediaEngine? _engine;
  PlayerBloc? _player;
  Channel? _liveChannel;
  PlaybackRequest? _liveRequest;
  String? _liveNow;

  static const _tabs = [
    AuroraTab(label: 'Início', icon: Icons.home_outlined, selectedIcon: Icons.home_rounded),
    AuroraTab(label: 'Ao vivo', icon: Icons.live_tv_outlined, selectedIcon: Icons.live_tv_rounded),
    AuroraTab(label: 'Filmes', icon: Icons.movie_outlined, selectedIcon: Icons.movie_rounded),
    AuroraTab(label: 'Séries', icon: Icons.video_library_outlined, selectedIcon: Icons.video_library_rounded),
    AuroraTab(label: 'Ajustes', icon: Icons.tune_outlined, selectedIcon: Icons.tune_rounded),
  ];
  static const _titles = ['Início', 'Ao vivo', 'Filmes', 'Séries', 'Ajustes'];

  @override
  void initState() {
    super.initState();
    _bloc.add(const HomeStarted());
  }

  @override
  void dispose() {
    _bloc.close();
    final engine = _engine;
    final player = _player;
    if (player != null) {
      player.close().whenComplete(() => engine?.dispose());
    } else {
      engine?.dispose();
    }
    super.dispose();
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    // A playlist pode ter mudado: remonta as abas.
    setState(() {
      _visited
        ..clear()
        ..add(_tab);
    });
    _bloc.add(const HomeStarted());
  }

  Future<void> _reload(PlaylistAccount account) async {
    _stopLive();
    await getIt<InvalidateCatalog>()(account.id);
    if (!mounted) return;
    setState(() {
      _generation++;
      _visited
        ..clear()
        ..add(_tab);
    });
  }

  void _select(int i) => setState(() {
        _tab = i;
        _visited.add(i);
      });

  void _preview(Channel channel, PlaybackRequest request, String? nowTitle) {
    final engine = _engine ??= getIt<MediaEngine>();
    final player = _player ??= getIt<PlayerBloc>(param1: engine);
    setState(() {
      _liveChannel = channel;
      _liveRequest = request;
      _liveNow = nowTitle;
    });
    player.add(PlayerStarted(request));
  }

  void _stopLive() {
    if (_liveChannel == null) return;
    _player?.add(const PlayerStopped());
    setState(() {
      _liveChannel = null;
      _liveRequest = null;
      _liveNow = null;
    });
  }

  /// Tela cheia: o mini player para (um decodificador só) e volta depois.
  Future<void> _openLiveFull() async {
    final request = _liveRequest;
    final player = _player;
    if (request == null || player == null) return;
    player.add(const PlayerStopped());
    await PlayerPage.open(context, request);
    if (!mounted || _liveRequest != request) return;
    player.add(PlayerStarted(request));
  }

  Widget _tabFor(int i, PlaylistAccount account) => switch (i) {
        0 => HomeTab(key: _homeKey, account: account, onOpenLive: () => _select(1)),
        1 => MobileLivePage(account: account, onPreview: _preview, playingId: _liveChannel?.id),
        2 => MobileVodPage(account: account, type: ContentType.movie),
        3 => MobileVodPage(account: account, type: ContentType.series),
        _ => _SettingsTab(
            account: account,
            state: _bloc.state,
            onOpen: _push,
            onReload: () => _reload(account),
            onTmdbChanged: () {
              _homeKey.currentState?.refresh();
              setState(() {});
            },
          ),
      };

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    return BlocBuilder<HomeBloc, HomeState>(
      bloc: _bloc,
      builder: (context, state) {
        final account = state.account;
        if (state.status == HomeStatus.loading && account == null) {
          return const Scaffold(body: LoadingView());
        }
        if (state.status == HomeStatus.noAccount || account == null) {
          return Scaffold(body: _Welcome(onAdd: () => _push(const PlaylistsPage())));
        }
        final live = _liveChannel;
        final player = _player;
        return Scaffold(
          extendBody: true,
          body: DecoratedBox(
            decoration: AppTheme.backgroundGradient,
            child: Column(
              children: [
                if (_tab != 0)
                  SafeArea(
                    bottom: false,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                        child: AnimatedSwitcher(
                          duration: reduced ? Duration.zero : const Duration(milliseconds: 350),
                          transitionBuilder: (child, a) => FadeTransition(
                            opacity: a,
                            child: SlideTransition(
                              position: Tween(begin: const Offset(0, 0.25), end: Offset.zero)
                                  .animate(CurvedAnimation(parent: a, curve: AppMotion.emphasized)),
                              child: child,
                            ),
                          ),
                          child: Text(_titles[_tab], key: ValueKey(_tab), style: AppTheme.title(30)),
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: IndexedStack(
                    key: ValueKey('${account.id}-$_generation'),
                    index: _tab,
                    children: [
                      for (var i = 0; i < _titles.length; i++)
                        _visited.contains(i)
                            ? TabReveal(active: i == _tab, child: _tabFor(i, account))
                            : const SizedBox.shrink(),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedSwitcher(
                duration: reduced ? Duration.zero : const Duration(milliseconds: 500),
                switchInCurve: AppMotion.sheet,
                switchOutCurve: AppMotion.exit,
                transitionBuilder: (child, a) => FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, 0.6), end: Offset.zero).animate(a),
                    child: child,
                  ),
                ),
                child: live == null || player == null
                    ? const SizedBox(key: ValueKey('none'), width: double.infinity)
                    : LiveMiniPlayer(
                        key: const ValueKey('mini'),
                        engine: _engine!,
                        bloc: player,
                        title: live.name,
                        subtitle: _liveNow,
                        onOpen: _openLiveFull,
                        onClose: _stopLive,
                      ),
              ),
              AuroraTabBar(tabs: _tabs, index: _tab, onSelected: _select),
            ],
          ),
        );
      },
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: AppTheme.backgroundGradient,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FadeRise(child: LumeMark(size: 72)),
              const SizedBox(height: 20),
              FadeRise(index: 1, child: Text('Lume IPTV', style: AppTheme.hero(40))),
              const SizedBox(height: 10),
              const FadeRise(
                index: 2,
                child: Text(
                  'Cadastre sua lista (Xtream ou M3U) para começar.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, height: 1.45),
                ),
              ),
              const SizedBox(height: 28),
              FadeRise(
                index: 3,
                child: FilledButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.playlist_add),
                  label: const Text('Adicionar playlist'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsTab extends StatelessWidget {
  const _SettingsTab({
    required this.account,
    required this.state,
    required this.onOpen,
    required this.onReload,
    required this.onTmdbChanged,
  });

  final PlaylistAccount account;
  final HomeState state;
  final Future<void> Function(Widget page) onOpen;
  final VoidCallback onReload;
  final VoidCallback onTmdbChanged;

  Future<void> _editTmdbKey(BuildContext context) async {
    final repo = getIt<HighlightsRepository>();
    final controller = TextEditingController(text: repo.apiKey);
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Chave do TMDB'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Grátis em themoviedb.org › Configurações › API (a "API Key" ou o "Token de Leitura"). '
              'Sem ela, o Início fica sem os destaques da semana.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13, height: 1.45),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              autocorrect: false,
              decoration: const InputDecoration(hintText: 'Cole a chave aqui', fillColor: AppColors.surfaceHigh),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Salvar')),
        ],
      ),
    );
    if (saved == true) {
      await repo.saveApiKey(controller.text);
      onTmdbChanged();
    }
    controller.dispose();
  }

  String get _accountLine {
    String two(int v) => v.toString().padLeft(2, '0');
    final info = state.info;
    final parts = [
      account.isXtream ? 'Xtream Codes' : 'M3U',
      if (info?.expiresAt case final d?) 'vence ${two(d.day)}/${two(d.month)}/${d.year}',
      if (info?.maxConnections case final max?) '${info?.activeConnections ?? 0} de $max telas',
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final items = [
      (Icons.auto_awesome, 'Destaques (TMDB)',
          getIt<HighlightsRepository>().apiKey.isEmpty ? 'Sem chave' : 'Chave salva', () => _editTmdbKey(context)),
      (Icons.tune, 'Configurações', 'Formato do ao vivo, PIN, categorias, dados',
          () => onOpen(SettingsPage(account: account))),
      (Icons.playlist_play, 'Playlists', 'Adicionar, trocar ou sincronizar listas', () => onOpen(const PlaylistsPage())),
    ];
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 4, 16, MediaQuery.paddingOf(context).bottom + 16),
      children: [
        FadeRise(
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF2A2231), AppColors.surface]),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('LISTA EM USO', style: AppTheme.overline),
                const SizedBox(height: 8),
                Text(account.name, style: AppTheme.title(22)),
                const SizedBox(height: 4),
                Text(_accountLine, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton(onPressed: () => onOpen(const PlaylistsPage()), child: const Text('Trocar lista')),
                    OutlinedButton.icon(
                      onPressed: onReload,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Recarregar listas'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(indent: 20, endIndent: 20),
                FadeRise(
                  index: i + 1,
                  child: ListTile(
                    leading: Icon(items[i].$1),
                    title: Text(items[i].$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(items[i].$3),
                    trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted),
                    onTap: items[i].$4,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
