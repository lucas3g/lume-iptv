import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../account/presentation/pages/playlists_page.dart';
import '../../../catalog/domain/entities/content_type.dart';
import '../../../catalog/presentation/pages/live_tv_page.dart';
import '../../../catalog/presentation/pages/vod_page.dart';
import '../../../library/presentation/pages/settings_page.dart';
import '../bloc/home_bloc.dart';
import '../widgets/account_footer.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final HomeBloc _bloc = getIt<HomeBloc>();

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
    // A conta selecionada pode ter mudado em Playlists/Configurações.
    _bloc.add(const HomeStarted());
  }

  void _openContent(PlaylistAccount? account, Widget Function(PlaylistAccount) builder) {
    if (account == null) {
      _push(const PlaylistsPage());
      return;
    }
    _push(builder(account));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: AppTheme.backgroundGradient,
        child: SafeArea(
          child: BlocBuilder<HomeBloc, HomeState>(
            bloc: _bloc,
            builder: (context, state) {
              if (state.status == HomeStatus.loading) return const LoadingView();
              final account = state.account;
              return Padding(
                padding: const EdgeInsets.fromLTRB(48, 32, 48, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Header(),
                    const SizedBox(height: 32),
                    Expanded(
                      child: FocusTraversalGroup(
                        child: Column(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Row(
                                children: [
                                  _MenuCard(
                                    icon: Icons.live_tv,
                                    label: 'TV ao Vivo',
                                    autofocus: true,
                                    onTap: () =>
                                        _openContent(account, (a) => LiveTvPage(account: a)),
                                  ),
                                  _MenuCard(
                                    icon: Icons.movie,
                                    label: 'Filmes',
                                    onTap: () => _openContent(
                                      account,
                                      (a) => VodPage(account: a, type: ContentType.movie),
                                    ),
                                  ),
                                  _MenuCard(
                                    icon: Icons.video_library,
                                    label: 'Séries',
                                    onTap: () => _openContent(
                                      account,
                                      (a) => VodPage(account: a, type: ContentType.series),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                            Expanded(
                              flex: 2,
                              child: Row(
                                children: [
                                  _MenuCard(
                                    icon: Icons.playlist_play,
                                    label: 'Playlists',
                                    small: true,
                                    onTap: () => _push(const PlaylistsPage()),
                                  ),
                                  _MenuCard(
                                    icon: Icons.settings,
                                    label: 'Configurações',
                                    small: true,
                                    onTap: () => _push(SettingsPage(account: account)),
                                  ),
                                  _MenuCard(
                                    icon: Icons.refresh,
                                    label: 'Recarregar',
                                    small: true,
                                    onTap: () => _bloc.add(const HomeReloadRequested()),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    AccountFooter(state: state),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.play_circle_fill, size: 44, color: AppColors.accent),
        const SizedBox(width: 12),
        const Text(
          'IPTV Player',
          style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: 0.5),
        ),
        const Spacer(),
        StreamBuilder<DateTime>(
          stream: Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now()),
          initialData: DateTime.now(),
          builder: (_, snap) {
            final now = snap.data!;
            String two(int v) => v.toString().padLeft(2, '0');
            return Text(
              '${two(now.hour)}:${two(now.minute)}',
              style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600),
            );
          },
        ),
      ],
    );
  }
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    required this.icon,
    required this.label,
    required this.onTap,
    this.autofocus = false,
    this.small = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool autofocus;
  final bool small;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: FocusableTile(
          autofocus: autofocus,
          onTap: onTap,
          color: AppColors.menuCard,
          borderRadius: 18,
          focusScale: 1.04,
          padding: const EdgeInsets.all(16),
          child: SizedBox.expand(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: small ? 40 : 72),
                const SizedBox(height: 12),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: small ? 18 : 26,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
