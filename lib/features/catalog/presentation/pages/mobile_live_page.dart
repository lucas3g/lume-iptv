import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/pin_dialog.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../player/domain/entities/playback.dart';
import '../../../player/presentation/pages/player_page.dart';
import '../../domain/entities/channel.dart';
import '../../domain/entities/epg_program.dart';
import '../../domain/usecases/catalog_usecases.dart';
import '../bloc/live/live_tv_bloc.dart';
import '../widgets/category_chips.dart';
import '../widgets/category_column.dart';
import '../widgets/channel_logo.dart';
import '../widgets/epg_panel.dart';

/// TV ao vivo no celular: busca, categorias em faixa e lista de canais com o
/// programa de agora. Toque toca no mini player ([onPreview]) ou, sem ele, em
/// tela cheia; segurar favorita; (i) abre o guia.
class MobileLivePage extends StatefulWidget {
  const MobileLivePage({super.key, required this.account, this.onPreview, this.playingId});

  final PlaylistAccount account;

  /// Toca o canal no mini player da tela de abas.
  final void Function(Channel channel, PlaybackRequest request, String? nowTitle)? onPreview;

  /// Canal tocando no mini player (ganha o equalizador).
  final String? playingId;

  @override
  State<MobileLivePage> createState() => _MobileLivePageState();
}

class _MobileLivePageState extends State<MobileLivePage> {
  final LiveTvBloc _bloc = getIt<LiveTvBloc>();
  final GetChannelEpg _getEpg = getIt<GetChannelEpg>();

  /// Guia por canal, pedido só para as linhas que aparecem na tela.
  final _epg = <String, Future<List<EpgProgram>>>{};

  @override
  void initState() {
    super.initState();
    _bloc.add(LiveTvStarted(widget.account));
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  Future<List<EpgProgram>> _epgOf(Channel c) => _epg[c.id] ??= _getEpg(ItemParams(widget.account, c))
      .then((r) => r is Success<List<EpgProgram>> ? r.value : const <EpgProgram>[]);

  Future<void> _onCategory(CategoryEntry entry) async {
    if (_bloc.isCategoryLocked(entry.id)) {
      final ok = await showPinDialog(context, validate: _bloc.validatePin);
      if (ok) _bloc.add(LiveCategoryUnlocked(entry.id));
      return;
    }
    _bloc.add(LiveCategorySelected(entry.id));
  }

  void _play(Channel c) {
    final request = _bloc.playbackFor(c);
    if (request != null) PlayerPage.open(context, request);
  }

  Future<void> _tap(Channel c) async {
    final preview = widget.onPreview;
    final request = _bloc.playbackFor(c);
    if (preview == null || request == null) return _play(c);
    final now = DateTime.now();
    final programs = await _epgOf(c);
    preview(c, request, programs.where((p) => p.isLive(now)).firstOrNull?.title);
  }

  void _toggleFavorite(Channel c) {
    final added = !_bloc.state.favorites.contains(c.id);
    _bloc.add(LiveFavoriteToggled(c));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(added ? '${c.name} nos favoritos' : '${c.name} fora dos favoritos'),
        duration: const Duration(seconds: 2),
      ));
  }

  Future<void> _showGuide(Channel c) => showModalBottomSheet<void>(
        context: context,
        backgroundColor: AppColors.background,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (ctx) => SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.6,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ChannelLogo(channel: c, width: 48, height: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(c.name, style: const TextStyle(fontFamily: 'Bricolage', fontSize: 20, fontWeight: FontWeight.w700)),
                    ),
                    FilledButton.icon(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _play(c);
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Assistir'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: FutureBuilder<List<EpgProgram>>(
                    future: _epgOf(c),
                    builder: (_, snap) => EpgPanel(
                      programs: snap.data ?? const [],
                      loading: snap.connectionState != ConnectionState.done,
                      onCatchup: widget.account.isXtream
                          ? (p) {
                              final request = _bloc.catchupFor(c, p);
                              if (request == null) return;
                              Navigator.of(ctx).pop();
                              PlayerPage.open(context, request);
                            }
                          : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  List<CategoryEntry> _entries(LiveTvState s) => [
        const CategoryEntry(id: LiveTvBloc.allId, name: 'Todos', count: 0, icon: Icons.apps),
        const CategoryEntry(id: LiveTvBloc.favoritesId, name: 'Favoritos', count: 0, icon: Icons.star),
        for (final c in s.categories)
          CategoryEntry(id: c.id, name: c.name, count: 0, locked: _bloc.isCategoryLocked(c.id)),
      ];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LiveTvBloc, LiveTvState>(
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
        return Column(
          children: [
            MobileSearchField(hint: 'Buscar canal', onChanged: (q) => _bloc.add(LiveSearchChanged(q))),
            CategoryChips(
              entries: _entries(state),
              selectedId: state.selectedCategoryId,
              onSelected: _onCategory,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: state.visible.isEmpty
                  ? const EmptyView(message: 'Nenhum canal')
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(8, 0, 8, MediaQuery.paddingOf(context).bottom + 12),
                      itemCount: state.visible.length,
                      itemExtent: 76,
                      itemBuilder: (_, i) {
                        final c = state.visible[i];
                        return _ChannelRow(
                          channel: c,
                          playing: c.id == widget.playingId,
                          favorite: state.favorites.contains(c.id),
                          epg: _epgOf(c),
                          onTap: () => _tap(c),
                          onLongPress: () => _toggleFavorite(c),
                          onInfo: () => _showGuide(c),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _ChannelRow extends StatelessWidget {
  const _ChannelRow({
    required this.channel,
    required this.playing,
    required this.favorite,
    required this.epg,
    required this.onTap,
    required this.onLongPress,
    required this.onInfo,
  });

  final Channel channel;
  final bool playing;
  final bool favorite;
  final Future<List<EpgProgram>> epg;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      onLongPress: onLongPress,
      pressedScale: 0.97,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        margin: const EdgeInsets.symmetric(vertical: 2),
        padding: const EdgeInsets.only(left: 8),
        decoration: BoxDecoration(
          color: playing ? AppColors.surfaceHigh : Colors.transparent,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: 52,
                height: 52,
                color: AppColors.surface,
                padding: const EdgeInsets.all(6),
                child: ChannelLogo(channel: channel),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('${channel.num}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          channel.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (favorite)
                        const Padding(
                          padding: EdgeInsets.only(left: 6),
                          child: Icon(Icons.star, size: 15, color: AppColors.favorite),
                        ),
                    ],
                  ),
                  FutureBuilder<List<EpgProgram>>(
                    future: epg,
                    builder: (_, snap) {
                      final now = DateTime.now();
                      final programs = snap.data ?? const <EpgProgram>[];
                      final current = programs.where((p) => p.isLive(now)).firstOrNull;
                      final next = programs.where((p) => p.start.isAfter(now)).firstOrNull;
                      if (current == null && next == null) return const SizedBox.shrink();
                      String hm(DateTime d) =>
                          '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
                      final text = current != null ? current.title : 'A seguir ${hm(next!.start)}: ${next.title}';
                      final total = current?.length.inSeconds ?? 0;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 3),
                          Text(
                            text,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, color: AppColors.textSoft),
                          ),
                          if (current != null && total > 0) ...[
                            const SizedBox(height: 6),
                            GrowBar(
                              value: now.difference(current.start).inSeconds / total,
                              color: AppColors.live,
                              height: 3,
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            if (playing) const Padding(padding: EdgeInsets.only(left: 10), child: Equalizer()),
            IconButton(
              onPressed: onInfo,
              icon: const Icon(Icons.info_outline, size: 20, color: AppColors.textSecondary),
              tooltip: 'Guia',
            ),
          ],
        ),
      ),
    );
  }
}
