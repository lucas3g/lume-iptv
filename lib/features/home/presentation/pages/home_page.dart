import 'dart:io';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/lume_mark.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../account/presentation/pages/playlists_page.dart';
import '../../../catalog/domain/entities/content_type.dart';
import '../../../catalog/domain/usecases/catalog_usecases.dart';
import '../../../catalog/presentation/pages/live_tv_page.dart';
import '../../../catalog/presentation/pages/vod_page.dart';
import '../../../library/presentation/pages/settings_page.dart';
import '../bloc/home_bloc.dart';
import 'home_tab.dart';

/// Tablet e desktop: barra lateral (Início · Ao vivo · Filmes · Séries) e a
/// seção escolhida ao lado. No Mac a barra flutua translúcida; no Windows ela
/// fica rente à janela, com um indicador que desliza.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final HomeBloc _bloc = getIt<HomeBloc>();
  final _homeKey = GlobalKey<HomeTabState>();
  int _section = 0;
  final _visited = <int>{0};

  /// Muda ao recarregar as listas: as seções são montadas de novo.
  int _generation = 0;

  static const _titles = ['Início', 'Ao vivo', 'Filmes', 'Séries'];

  /// Mac: barra flutuante translúcida. Windows e Linux: barra rente.
  bool get _mac => Platform.isMacOS;

  @override
  void initState() {
    super.initState();
    _bloc.add(const HomeStarted());
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  Future<void> _push(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    // A playlist pode ter mudado em Playlists/Configurações.
    final before = _bloc.state.account?.id;
    _bloc.add(const HomeStarted());
    final after = await _bloc.stream.firstWhere((s) => s.status != HomeStatus.loading);
    if (!mounted || after.account?.id == before) return;
    setState(() {
      _generation++;
      _visited
        ..clear()
        ..add(_section);
    });
  }

  void _select(int i) {
    if (i > 0 && _bloc.state.account == null) {
      _push(const PlaylistsPage());
      return;
    }
    setState(() {
      _section = i;
      _visited.add(i);
    });
  }

  Future<void> _reload() async {
    final account = _bloc.state.account;
    if (account == null) return;
    await getIt<InvalidateCatalog>()(account.id);
    if (!mounted) return;
    setState(() {
      _generation++;
      _visited
        ..clear()
        ..add(_section);
    });
    _bloc.add(const HomeStarted());
  }

  Widget _sectionFor(int i, PlaylistAccount account) => switch (i) {
        0 => HomeTab(key: _homeKey, account: account, wide: true, onOpenLive: () => _select(1)),
        1 => LiveTvPage(account: account, embedded: true, active: _section == 1),
        2 => VodPage(account: account, type: ContentType.movie, embedded: true),
        _ => VodPage(account: account, type: ContentType.series, embedded: true),
      };

  Widget _content(HomeState state) {
    final account = state.account;
    if (state.status == HomeStatus.loading && account == null) return const LoadingView();
    if (account == null) return _Welcome(onAdd: () => _push(const PlaylistsPage()));
    final reduced = AppMotion.reduced(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_section != 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 18, 28, 14),
            child: Align(
              alignment: Alignment.centerLeft,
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
                child: Text(_titles[_section], key: ValueKey(_section), style: AppTheme.title(32)),
              ),
            ),
          ),
        Expanded(
          child: IndexedStack(
            key: ValueKey('${account.id}-$_generation'),
            index: _section,
            children: [
              for (var i = 0; i < _titles.length; i++)
                _visited.contains(i)
                    ? TabReveal(active: i == _section, child: _sectionFor(i, account))
                    : const SizedBox.shrink(),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: BlocBuilder<HomeBloc, HomeState>(
        bloc: _bloc,
        builder: (context, state) {
          final top = MediaQuery.paddingOf(context).top;
          final sidebar = _Sidebar(
            mac: _mac,
            topInset: top,
            index: _section,
            state: state,
            onSelect: _select,
            onPlaylists: () => _push(const PlaylistsPage()),
            onSettings: () => _push(SettingsPage(account: state.account)),
            onReload: _reload,
          );
          // A seção cuida do próprio espaço de cima.
          final content = MediaQuery.removePadding(context: context, removeTop: true, child: _content(state));
          if (_mac) {
            return DecoratedBox(
              decoration: AppTheme.backgroundGradient,
              child: Stack(
                children: [
                  Positioned(left: 252, right: 0, top: top, bottom: 0, child: content),
                  Positioned(left: 10, top: 10, bottom: 10, width: 232, child: sidebar),
                ],
              ),
            );
          }
          return DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1D1922), Color(0xFF16131A), Color(0xFF18141B)],
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(width: 240, child: sidebar),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xB8121016),
                      borderRadius: const BorderRadius.only(topLeft: Radius.circular(10)),
                      border: Border.all(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: content,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _NavItem {
  const _NavItem(this.label, this.icon);

  final String label;
  final IconData icon;
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.mac,
    required this.topInset,
    required this.index,
    required this.state,
    required this.onSelect,
    required this.onPlaylists,
    required this.onSettings,
    required this.onReload,
  });

  final bool mac;
  final double topInset;
  final int index;
  final HomeState state;
  final ValueChanged<int> onSelect;
  final VoidCallback onPlaylists;
  final VoidCallback onSettings;
  final VoidCallback onReload;

  static const _items = [
    _NavItem('Início', Icons.home_rounded),
    _NavItem('Ao vivo', Icons.live_tv_rounded),
    _NavItem('Filmes', Icons.movie_rounded),
    _NavItem('Séries', Icons.video_library_rounded),
  ];
  static const _itemHeight = 40.0;
  static const _gap = 4.0;

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    final radius = mac ? 10.0 : 6.0;
    final indicator = mac
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(radius),
            ),
          )
        : Stack(
            children: [
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(color: const Color(0x12F5EFE6), borderRadius: BorderRadius.circular(radius)),
                ),
              ),
              Positioned(
                left: 0,
                top: 12,
                bottom: 12,
                width: 3,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(3)),
                ),
              ),
            ],
          );

    final body = Padding(
      padding: EdgeInsets.fromLTRB(mac ? 10 : 6, mac ? 14 : 8, mac ? 10 : 6, mac ? 12 : 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (mac) ...[
            // Espaço dos botões da janela.
            SizedBox(height: topInset > 0 ? 24 : 4),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 18),
              child: Row(
                children: [
                  const LumeMark(),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text.rich(
                      TextSpan(
                        text: 'Lume ',
                        style: AppTheme.hero(22).copyWith(height: 1.2),
                        children: const [
                          TextSpan(
                            text: 'IPTV',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 1.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.fade,
                      softWrap: false,
                    ),
                  ),
                ],
              ),
            ),
          ],
          SizedBox(
            height: _items.length * (_itemHeight + _gap),
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: reduced ? Duration.zero : const Duration(milliseconds: 500),
                  curve: AppMotion.springSoft,
                  left: 0,
                  right: 0,
                  top: index * (_itemHeight + _gap),
                  height: _itemHeight,
                  child: indicator,
                ),
                FocusTraversalGroup(
                  child: Column(
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: _gap),
                          child: _SideButton(
                            item: _items[i],
                            selected: i == index,
                            mac: mac,
                            radius: radius,
                            autofocus: i == 0,
                            onTap: () => onSelect(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          _SideButton(item: const _NavItem('Playlists', Icons.playlist_play_rounded), mac: mac, radius: radius, onTap: onPlaylists),
          const SizedBox(height: _gap),
          _SideButton(item: const _NavItem('Configurações', Icons.tune_rounded), mac: mac, radius: radius, onTap: onSettings),
          if (state.account != null) ...[
            const SizedBox(height: _gap),
            _SideButton(item: const _NavItem('Recarregar listas', Icons.refresh_rounded), mac: mac, radius: radius, onTap: onReload),
          ],
          const SizedBox(height: 12),
          _AccountCard(state: state, mac: mac, onTap: onPlaylists),
        ],
      ),
    );

    if (!mac) return body;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x59000000), blurRadius: 50, offset: Offset(0, 20))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xB8201C26),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0x12F5EFE6)),
            ),
            child: body,
          ),
        ),
      ),
    );
  }
}

class _SideButton extends StatelessWidget {
  const _SideButton({
    required this.item,
    required this.mac,
    required this.radius,
    required this.onTap,
    this.selected = false,
    this.autofocus = false,
  });

  final _NavItem item;
  final bool mac;
  final double radius;
  final VoidCallback onTap;
  final bool selected;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? (mac ? AppColors.accentSoft : AppColors.text) : AppColors.textSoft;
    return SizedBox(
      height: _Sidebar._itemHeight,
      child: FocusableTile(
        onTap: onTap,
        autofocus: autofocus,
        color: Colors.transparent,
        foreground: fg,
        borderRadius: radius,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Icon(item.icon, size: 19),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14, fontWeight: selected ? FontWeight.w600 : FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.state, required this.mac, required this.onTap});

  final HomeState state;
  final bool mac;
  final VoidCallback onTap;

  String get _status {
    String two(int v) => v.toString().padLeft(2, '0');
    final info = state.info;
    if (state.infoError != null) return state.infoError!;
    if (info == null) return state.account!.isXtream ? 'Xtream Codes' : 'Lista M3U';
    final status = info.isTrial ? '${info.status} (teste)' : info.status;
    final expires = info.expiresAt;
    return expires == null ? status : '$status · vence ${two(expires.day)}/${two(expires.month)}/${expires.year}';
  }

  @override
  Widget build(BuildContext context) {
    final account = state.account;
    return FocusableTile(
      onTap: onTap,
      color: mac ? const Color(0x73121016) : const Color(0x0AF5EFE6),
      borderRadius: mac ? 12 : 8,
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(10)),
            child: account == null
                ? const Icon(Icons.add, size: 18, color: AppColors.onAccent)
                : Text(
                    account.name.isEmpty ? '?' : account.name.characters.first.toUpperCase(),
                    style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.onAccent),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  account?.name ?? 'Nenhuma lista',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text(
                  account == null ? 'Toque para adicionar' : _status,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: state.info != null && !state.info!.isActive ? AppColors.favorite : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const FadeRise(child: LumeMark(size: 84)),
          const SizedBox(height: 22),
          FadeRise(index: 1, child: Text('Bem-vindo ao Lume', style: AppTheme.hero(44))),
          const SizedBox(height: 12),
          const FadeRise(
            index: 2,
            child: Text(
              'Cadastre sua lista (Xtream Codes ou M3U) para ver canais, filmes e séries.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 15),
            ),
          ),
          const SizedBox(height: 28),
          FadeRise(
            index: 3,
            child: FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.playlist_add),
              label: const Text('Cadastrar uma lista'),
            ),
          ),
        ],
      ),
    );
  }
}
