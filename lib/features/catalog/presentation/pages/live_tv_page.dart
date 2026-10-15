import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/network_logo.dart';
import '../../../../core/widgets/pin_dialog.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../player/data/engine/media_kit_engine.dart';
import '../../../player/domain/entities/playback.dart';
import '../../../player/presentation/bloc/player_bloc.dart';
import '../../../player/presentation/pages/player_page.dart';
import '../../../player/presentation/widgets/video_surface.dart';
import '../../domain/entities/channel.dart';
import '../../domain/entities/epg_program.dart';
import '../bloc/live/live_tv_bloc.dart';
import '../widgets/category_column.dart';
import '../widgets/epg_panel.dart';

/// TV ao vivo: categorias | canais | mini-player + EPG.
/// Clique/Enter num canal toca no mini-player; de novo abre em tela cheia.
/// Tecla F no canal focado alterna favorito.
class LiveTvPage extends StatefulWidget {
  const LiveTvPage({super.key, required this.account});

  final PlaylistAccount account;

  @override
  State<LiveTvPage> createState() => _LiveTvPageState();
}

class _LiveTvPageState extends State<LiveTvPage> {
  final LiveTvBloc _bloc = getIt<LiveTvBloc>();
  final MediaKitEngine _previewEngine = getIt<MediaKitEngine>();
  late final PlayerBloc _previewBloc = getIt<PlayerBloc>(param1: _previewEngine);

  Channel? _previewing;

  @override
  void initState() {
    super.initState();
    _bloc.add(LiveTvStarted(widget.account));
  }

  @override
  void dispose() {
    _bloc.close();
    _previewBloc.close().whenComplete(_previewEngine.dispose);
    super.dispose();
  }

  Future<void> _onCategory(CategoryEntry entry) async {
    if (_bloc.isCategoryLocked(entry.id)) {
      final ok = await showPinDialog(context, validate: _bloc.validatePin);
      if (ok) _bloc.add(LiveCategoryUnlocked(entry.id));
      return;
    }
    _bloc.add(LiveCategorySelected(entry.id));
  }

  void _startPreview(Channel channel) {
    final request = _bloc.playbackFor(channel);
    if (request == null) return;
    setState(() => _previewing = channel);
    _previewBloc.add(PlayerStarted(request));
  }

  Future<void> _openFullScreen(PlaybackRequest request) async {
    _previewBloc.add(const PlayerStopped());
    await PlayerPage.open(context, request);
    if (!mounted) return;
    final last = _previewing;
    if (last != null) _startPreview(last);
  }

  void _onChannelTap(Channel channel) {
    if (_previewing?.id == channel.id) {
      final request = _bloc.playbackFor(channel);
      if (request != null) _openFullScreen(request);
    } else {
      _startPreview(channel);
    }
  }

  void _onCatchup(EpgProgram program) {
    final channel = _bloc.state.focusedChannel;
    if (channel == null) return;
    final request = _bloc.catchupFor(channel, program);
    if (request != null) _openFullScreen(request);
  }

  void _toggleFocusedFavorite() {
    final channel = _bloc.state.focusedChannel;
    if (channel != null) _bloc.add(LiveFavoriteToggled(channel));
  }

  List<CategoryEntry> _entries(LiveTvState s) => [
        CategoryEntry(
          id: LiveTvBloc.allId,
          name: 'Todos',
          count: s.countFor(LiveTvBloc.allId),
          icon: Icons.apps,
        ),
        CategoryEntry(
          id: LiveTvBloc.favoritesId,
          name: 'Favoritos',
          count: s.countFor(LiveTvBloc.favoritesId),
          icon: Icons.star,
        ),
        for (final c in s.categories)
          CategoryEntry(
            id: c.id,
            name: c.name,
            count: s.countFor(c.id),
            locked: _bloc.isCategoryLocked(c.id),
          ),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('TV ao Vivo — ${widget.account.name}')),
      body: DecoratedBox(
        decoration: AppTheme.backgroundGradient,
        child: BlocBuilder<LiveTvBloc, LiveTvState>(
          bloc: _bloc,
          builder: (context, state) {
            switch (state.status) {
              case LiveTvStatus.loading:
                return const LoadingView(message: 'Carregando canais...');
              case LiveTvStatus.error:
                return ErrorView(
                  message: state.error ?? 'Erro ao carregar canais',
                  onRetry: () => _bloc.add(LiveTvStarted(widget.account)),
                );
              case LiveTvStatus.ready:
                break;
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CategoryColumn(
                    entries: _entries(state),
                    selectedId: state.selectedCategoryId,
                    onSelected: _onCategory,
                  ),
                  const SizedBox(width: 16),
                  SizedBox(
                    width: 380,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: SearchField(
                            hint: 'Buscar canal',
                            onChanged: (q) => _bloc.add(LiveSearchChanged(q)),
                          ),
                        ),
                        Expanded(
                          child: CallbackShortcuts(
                            bindings: {
                              const SingleActivator(LogicalKeyboardKey.keyF):
                                  _toggleFocusedFavorite,
                            },
                            child: _ChannelList(
                              channels: state.visible,
                              favorites: state.favorites,
                              previewingId: _previewing?.id,
                              onFocused: (c) => _bloc.add(LiveChannelFocused(c)),
                              onTap: _onChannelTap,
                              onFavorite: (c) => _bloc.add(LiveFavoriteToggled(c)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _PreviewPanel(
                      engine: _previewEngine,
                      playerBloc: _previewBloc,
                      channel: _previewing,
                      focused: state.focusedChannel,
                      epg: state.epg,
                      epgLoading: state.epgLoading,
                      onFullScreen: _previewing == null ? null : () => _onChannelTap(_previewing!),
                      onCatchup: widget.account.isXtream ? _onCatchup : null,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _ChannelList extends StatelessWidget {
  const _ChannelList({
    required this.channels,
    required this.favorites,
    required this.previewingId,
    required this.onFocused,
    required this.onTap,
    required this.onFavorite,
  });

  final List<Channel> channels;
  final Set<String> favorites;
  final String? previewingId;
  final ValueChanged<Channel> onFocused;
  final ValueChanged<Channel> onTap;
  final ValueChanged<Channel> onFavorite;

  @override
  Widget build(BuildContext context) {
    if (channels.isEmpty) return const EmptyView(message: 'Nenhum canal');
    return FocusTraversalGroup(
      child: ListView.builder(
        itemCount: channels.length,
        itemExtent: 64,
        itemBuilder: (context, i) {
          final c = channels[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: FocusableTile(
              autofocus: i == 0,
              selected: c.id == previewingId,
              onTap: () => onTap(c),
              onLongPress: () => onFavorite(c),
              onFocusChange: (f) {
                if (f) onFocused(c);
              },
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  SizedBox(width: 44, child: Text('${c.num}', style: const TextStyle(fontSize: 13))),
                  NetworkLogo(url: c.logo, width: 52, height: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                  if (c.hasArchive) const Icon(Icons.history, size: 16),
                  if (favorites.contains(c.id))
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Icon(Icons.star, size: 18, color: AppColors.warning),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PreviewPanel extends StatelessWidget {
  const _PreviewPanel({
    required this.engine,
    required this.playerBloc,
    required this.channel,
    required this.focused,
    required this.epg,
    required this.epgLoading,
    required this.onFullScreen,
    required this.onCatchup,
  });

  final MediaKitEngine engine;
  final PlayerBloc playerBloc;
  final Channel? channel;
  final Channel? focused;
  final List<EpgProgram> epg;
  final bool epgLoading;
  final VoidCallback? onFullScreen;
  final ValueChanged<EpgProgram>? onCatchup;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        AspectRatio(
          aspectRatio: 16 / 9,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: GestureDetector(
              onDoubleTap: onFullScreen,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VideoSurface(engine: engine),
                  if (channel == null)
                    const Center(
                      child: Text(
                        'Selecione um canal\n(Enter de novo abre em tela cheia)',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white54),
                      ),
                    ),
                  BlocBuilder<PlayerBloc, PlayerState>(
                    bloc: playerBloc,
                    builder: (context, s) {
                      if (channel == null) return const SizedBox.shrink();
                      if (s.error != null) {
                        return const Center(
                          child: Icon(Icons.error_outline, size: 40, color: AppColors.warning),
                        );
                      }
                      return s.buffering
                          ? const Center(child: CircularProgressIndicator())
                          : const SizedBox.shrink();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (focused != null) ...[
          Text(
            focused!.name,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          NowPlayingInfo(programs: epg),
          const SizedBox(height: 8),
        ],
        Expanded(
          child: EpgPanel(programs: epg, loading: epgLoading, onCatchup: onCatchup),
        ),
      ],
    );
  }
}
