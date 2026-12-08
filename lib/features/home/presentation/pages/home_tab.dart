import 'package:material_ui/material_ui.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/result.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/network_logo.dart';
import '../../../../core/widgets/routes.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../catalog/domain/entities/channel.dart';
import '../../../catalog/domain/entities/content_type.dart';
import '../../../catalog/domain/entities/epg_program.dart';
import '../../../catalog/domain/entities/vod_item.dart';
import '../../../catalog/domain/usecases/catalog_usecases.dart';
import '../../../catalog/presentation/pages/detail_page.dart';
import '../../../catalog/presentation/widgets/channel_logo.dart';
import '../../../highlights/data/highlights_repository.dart';
import '../../../highlights/domain/highlight.dart';
import '../../../highlights/presentation/highlights_carousel.dart';
import '../../../library/domain/entities/watch_progress.dart';
import '../../../library/domain/usecases/library_usecases.dart';

/// Canal favorito com o programa de agora (nulo se o guia não tiver).
typedef _OnAir = (Channel, EpgProgram?);

/// Início (celular e desktop): destaques do TMDB que estão na playlist,
/// "continuar assistindo" e os canais favoritos no ar. [wide] = desktop.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key, required this.account, this.wide = false, this.onOpenLive});

  final PlaylistAccount account;
  final bool wide;

  /// Toque num canal de "No ar agora": abre o Ao vivo.
  final VoidCallback? onOpenLive;

  @override
  State<HomeTab> createState() => HomeTabState();
}

class HomeTabState extends State<HomeTab> {
  final HighlightsRepository _highlights = getIt<HighlightsRepository>();
  final GetContinueWatching _getContinue = getIt<GetContinueWatching>();
  final GetVodItems _getItems = getIt<GetVodItems>();
  final GetChannels _getChannels = getIt<GetChannels>();
  final GetChannelEpg _getEpg = getIt<GetChannelEpg>();
  final GetFavorites _getFavorites = getIt<GetFavorites>();

  late Future<List<MatchedHighlight>> _picks;
  late Future<List<(WatchProgress, VodItem)>> _continue;
  late Future<List<_OnAir>> _onAir;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _picks = _highlights.load(widget.account);
    _continue = _loadContinue();
    _onAir = _loadOnAir();
  }

  /// Relê tudo (ao voltar dos Ajustes ou do player).
  void refresh() => setState(_load);

  Future<List<(WatchProgress, VodItem)>> _loadContinue() async {
    final out = <(WatchProgress, VodItem)>[];
    for (final type in [ContentType.movie, ContentType.series]) {
      final progress = _getContinue(widget.account.id, type);
      if (progress.isEmpty) continue;
      final items = await _getItems(CatalogParams(widget.account, type));
      if (items is! Success<List<VodItem>>) continue;
      final byId = {for (final i in items.value) i.id: i};
      for (final p in progress) {
        if (byId[p.itemId] case final VodItem item) out.add((p, item));
      }
    }
    out.sort((a, b) => b.$1.updatedAt.compareTo(a.$1.updatedAt));
    return out;
  }

  Future<List<_OnAir>> _loadOnAir() async {
    final favorites = _getFavorites(widget.account.id, ContentType.live);
    if (favorites.isEmpty) return const [];
    final channels = await _getChannels(widget.account);
    if (channels is! Success<List<Channel>>) return const [];
    final picked = channels.value.where((c) => favorites.contains(c.id)).take(8).toList();
    final now = DateTime.now();
    return Future.wait(picked.map((c) async {
      final epg = await _getEpg(ItemParams(widget.account, c));
      final programs = epg is Success<List<EpgProgram>> ? epg.value : const <EpgProgram>[];
      return (c, programs.where((p) => p.isLive(now)).firstOrNull);
    }));
  }

  Future<void> _open(VodItem item) async {
    await Navigator.of(context).push(detailRoute<void>(DetailPage(account: widget.account, item: item)));
    if (mounted) setState(() => _continue = _loadContinue());
  }

  String get _greeting {
    final h = DateTime.now().hour;
    if (h >= 5 && h < 12) return 'Bom dia';
    if (h >= 12 && h < 18) return 'Boa tarde';
    return 'Boa noite';
  }

  @override
  Widget build(BuildContext context) {
    final wide = widget.wide;
    final side = wide ? 28.0 : 16.0;
    final top = wide ? 24.0 : MediaQuery.paddingOf(context).top + 8;
    return RefreshIndicator(
      onRefresh: () async {
        refresh();
        await _picks;
      },
      child: ListView(
        padding: EdgeInsets.fromLTRB(0, top, 0, MediaQuery.paddingOf(context).bottom + 24),
        children: [
          FadeRise(
            child: Padding(
              padding: EdgeInsets.fromLTRB(side + 4, 0, side, wide ? 20 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_greeting, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                  const SizedBox(height: 2),
                  Text('O que vamos ver?', style: AppTheme.title(wide ? 32 : 26)),
                ],
              ),
            ),
          ),
          FutureBuilder<List<MatchedHighlight>>(
            future: _picks,
            builder: (_, snap) {
              if (_highlights.apiKey.isEmpty) return _TmdbHint(margin: EdgeInsets.symmetric(horizontal: side));
              final Widget child;
              if (snap.connectionState != ConnectionState.done) {
                child = Container(
                  key: const ValueKey('loading'),
                  height: wide ? 460 : 400,
                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(28)),
                );
              } else {
                final items = snap.data ?? const [];
                child = items.isEmpty
                    ? const SizedBox.shrink(key: ValueKey('empty'))
                    : FadeRise(
                        key: const ValueKey('ready'),
                        index: 1,
                        child: HighlightsCarousel(items: items, wide: wide, onOpen: (m) => _open(m.item)),
                      );
              }
              return Padding(
                padding: EdgeInsets.symmetric(horizontal: side),
                child: AnimatedSwitcher(duration: const Duration(milliseconds: 400), child: child),
              );
            },
          ),
          FutureBuilder<List<(WatchProgress, VodItem)>>(
            future: _continue,
            builder: (_, snap) {
              final rows = snap.data ?? const [];
              if (rows.isEmpty) return const SizedBox.shrink();
              final cardWidth = wide ? 160.0 : 124.0;
              return _Section(
                title: 'Continuar assistindo',
                trailing: Text('${rows.length} ${rows.length == 1 ? 'título' : 'títulos'}',
                    style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                side: side,
                height: cardWidth * 1.5 + 52,
                children: [
                  for (var i = 0; i < rows.length; i++)
                    FadeRise(
                      index: i,
                      child: _ContinueCard(
                        width: cardWidth,
                        progress: rows[i].$1,
                        item: rows[i].$2,
                        onTap: () => _open(rows[i].$2),
                      ),
                    ),
                ],
              );
            },
          ),
          FutureBuilder<List<_OnAir>>(
            future: _onAir,
            builder: (_, snap) {
              final rows = snap.data ?? const [];
              if (rows.isEmpty) return const SizedBox.shrink();
              return _Section(
                title: 'No ar agora',
                leading: const Padding(padding: EdgeInsets.only(right: 10), child: LiveDot()),
                side: side,
                height: 142,
                children: [
                  for (var i = 0; i < rows.length; i++)
                    FadeRise(
                      index: i,
                      child: _OnAirCard(channel: rows[i].$1, program: rows[i].$2, onTap: widget.onOpenLive),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.side,
    required this.height,
    required this.children,
    this.leading,
    this.trailing,
  });

  final String title;
  final double side;
  final double height;
  final List<Widget> children;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(side + 4, 28, side + 4, 12),
          child: Row(
            children: [
              ?leading,
              Expanded(child: Text(title, style: AppTheme.title(20))),
              ?trailing,
            ],
          ),
        ),
        SizedBox(
          height: height,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: side),
            itemCount: children.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => children[i],
          ),
        ),
      ],
    );
  }
}

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.width, required this.progress, required this.item, required this.onTap});

  final double width;
  final WatchProgress progress;
  final VodItem item;
  final VoidCallback onTap;

  String get _left {
    if (progress.season != null) return 'T${progress.season} E${progress.episode}';
    final rest = progress.duration - progress.position;
    if (rest.inMinutes <= 0) return 'Quase no fim';
    final h = rest.inHours;
    final m = rest.inMinutes.remainder(60);
    return h > 0 ? 'Faltam ${h}h ${m}min' : 'Faltam $m min';
  }

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      hoverScale: 1.03,
      child: SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: AppColors.surface,
                      child: NetworkLogo(url: item.poster, fit: BoxFit.cover, placeholderIcon: Icons.movie),
                    ),
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 8,
                      child: GrowBar(value: progress.percent, trackColor: const Color(0x8C121016)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            Text(_left, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class _OnAirCard extends StatelessWidget {
  const _OnAirCard({required this.channel, required this.program, required this.onTap});

  final Channel channel;
  final EpgProgram? program;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = program;
    double elapsed = 0;
    if (p != null && p.length.inSeconds > 0) {
      elapsed = DateTime.now().difference(p.start).inSeconds / p.length.inSeconds;
    }
    return Pressable(
      onTap: onTap,
      hoverScale: 1.03,
      child: Container(
        width: 160,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(18)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 52,
                height: 36,
                color: AppColors.surfaceHigh,
                padding: const EdgeInsets.all(4),
                child: ChannelLogo(channel: channel),
              ),
            ),
            const SizedBox(height: 10),
            Text(channel.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(p?.title ?? 'Sem guia', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const Spacer(),
            GrowBar(value: elapsed, color: AppColors.live, height: 3),
          ],
        ),
      ),
    );
  }
}

class _TmdbHint extends StatelessWidget {
  const _TmdbHint({required this.margin});

  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) => FadeRise(
        index: 1,
        child: Container(
          margin: margin,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF2A2231), AppColors.surface]),
            borderRadius: BorderRadius.circular(22),
          ),
          child: const Row(
            children: [
              Icon(Icons.auto_awesome, color: AppColors.accent),
              SizedBox(width: 14),
              Expanded(
                child: Text(
                  'Destaques da semana: ponha a chave do TMDB em Ajustes › Destaques.',
                  style: TextStyle(color: AppColors.textSoft, height: 1.45),
                ),
              ),
            ],
          ),
        ),
      );
}
