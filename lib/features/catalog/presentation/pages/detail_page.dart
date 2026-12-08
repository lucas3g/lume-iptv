import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/focusable_tile.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/network_logo.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../account/domain/entities/playlist_account.dart';
import '../../../library/domain/entities/watch_progress.dart';
import '../../../player/domain/entities/playback.dart';
import '../../../player/presentation/pages/player_page.dart';
import '../../../player/presentation/widgets/player_controls.dart';
import '../../domain/entities/vod_detail.dart';
import '../../domain/entities/vod_item.dart';
import '../bloc/detail/detail_bloc.dart';

class DetailPage extends StatefulWidget {
  const DetailPage({super.key, required this.account, required this.item});

  final PlaylistAccount account;
  final VodItem item;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage> {
  final DetailBloc _bloc = getIt<DetailBloc>();

  @override
  void initState() {
    super.initState();
    _bloc.add(DetailStarted(widget.account, widget.item));
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  Future<void> _play(PlaybackRequest? request) async {
    if (request == null) return;
    await PlayerPage.open(context, request);
    _bloc.add(const DetailProgressRefreshed());
  }

  /// Pergunta "continuar de onde parou?" quando há progresso retomável.
  Future<bool?> _askResume(WatchProgress? progress) async {
    if (progress == null || !progress.isResumable) return false;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Continuar assistindo?'),
        actions: [
          FocusableTile(
            onTap: () => Navigator.of(ctx).pop(false),
            color: AppColors.surfaceHigh,
            child: const Text('Do início'),
          ),
          FocusableTile(
            autofocus: true,
            onTap: () => Navigator.of(ctx).pop(true),
            color: AppColors.accent,
            foreground: AppColors.onAccent,
            child: Text('Continuar de ${formatDuration(progress.position)}',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Future<void> _playEpisode(Episode episode) async {
    final resume = await _askResume(_bloc.state.episodeProgress[episode.id]);
    if (resume == null) return;
    await _play(_bloc.episodeRequest(episode, resume: resume));
  }

  @override
  Widget build(BuildContext context) {
    // Celular: pôster menor, textos menores e menos margem.
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Scaffold(
      backgroundColor: AppColors.background,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: _GlassIconButton(
              icon: compact ? Icons.keyboard_arrow_down_rounded : Icons.arrow_back_rounded,
              tooltip: compact ? 'Fechar' : 'Voltar (Esc)',
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      ),
      body: BlocBuilder<DetailBloc, DetailState>(
        bloc: _bloc,
        builder: (context, state) {
          if (state.status == DetailStatus.loading) return const LoadingView();
          if (state.status == DetailStatus.error) {
            return ErrorView(
              message: state.error ?? 'Erro ao carregar detalhes',
              onRetry: () => _bloc.add(DetailStarted(widget.account, widget.item)),
            );
          }
          final backdrop = state.movie?.backdrop ?? state.series?.backdrop ?? widget.item.poster;
          final heroHeight = compact ? 320.0 : 480.0;
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                height: heroHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (backdrop != null)
                      KenBurns(child: Opacity(opacity: 0.85, child: NetworkLogo(url: backdrop, fit: BoxFit.cover))),
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0x4D121016), Color(0x00121016), AppColors.background],
                          stops: [0, 0.3, 1],
                        ),
                      ),
                    ),
                    if (!compact)
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Color(0xE6121016), Color(0x00121016)],
                            stops: [0, 0.65],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: compact ? const EdgeInsets.fromLTRB(16, 120, 16, 8) : const EdgeInsets.fromLTRB(48, 72, 48, 24),
                  child: state.series != null
                      ? _SeriesBody(state: state, bloc: _bloc, onPlay: _playEpisode, compact: compact)
                      : _MovieBody(
                          state: state,
                          bloc: _bloc,
                          compact: compact,
                          onPlay: (resume) => _play(_bloc.movieRequest(resume: resume)),
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  const _GlassIconButton({required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: Pressable(
          onTap: onTap,
          semanticLabel: tooltip,
          child: Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(color: Color(0x8C121016), shape: BoxShape.circle),
            child: Icon(icon, color: AppColors.text, size: 22),
          ),
        ),
      );
}

class _Header extends StatelessWidget {
  const _Header({required this.item, required this.genre, required this.description,
      this.duration, this.cast, this.director, this.compact = false});

  final VodItem item;
  final String? genre;
  final String? description;
  final Duration? duration;
  final String? cast;
  final String? director;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final meta = [
      ?item.year,
      if (item.rating != null) '★ ${item.rating!.toStringAsFixed(1)}',
      if (duration != null) '${duration!.inMinutes} min',
      ?genre,
    ].join('  ·  ');
    const label = TextStyle(color: AppColors.textSecondary, height: 1.45);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        FadeRise(
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 40, offset: Offset(0, 18))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: compact ? 110 : 200,
                height: compact ? 165 : 300,
                child: ColoredBox(
                  color: AppColors.surface,
                  child: NetworkLogo(url: item.poster, fit: BoxFit.cover, placeholderIcon: Icons.movie),
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: compact ? 16 : 36),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FadeRise(
                index: 1,
                child: Text(item.name, maxLines: 3, overflow: TextOverflow.ellipsis,
                    style: AppTheme.hero(compact ? 28 : 52).copyWith(height: 1.02)),
              ),
              const SizedBox(height: 10),
              if (meta.isNotEmpty) FadeRise(index: 2, child: Text(meta, style: label)),
              if (description != null) ...[
                SizedBox(height: compact ? 10 : 16),
                FadeRise(
                  index: 3,
                  child: Text(description!, maxLines: compact ? 4 : 5, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: compact ? 13 : 15, height: 1.55, color: AppColors.textSoft)),
                ),
              ],
              if (!compact && (director != null || cast != null)) ...[
                const SizedBox(height: 12),
                FadeRise(
                  index: 4,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (director != null) Text('Direção: $director', style: label),
                      if (cast != null) Text('Elenco: $cast', maxLines: 2, overflow: TextOverflow.ellipsis, style: label),
                    ],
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

class _FavoriteButton extends StatelessWidget {
  const _FavoriteButton({required this.isFavorite, required this.onTap});

  final bool isFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final reduced = AppMotion.reduced(context);
    return FocusableTile(
      onTap: onTap,
      color: AppColors.surfaceHigh,
      borderRadius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: reduced ? Duration.zero : const Duration(milliseconds: 450),
            switchInCurve: AppMotion.spring,
            transitionBuilder: (child, a) => ScaleTransition(scale: a, child: child),
            child: Icon(
              isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
              key: ValueKey(isFavorite),
              color: isFavorite ? AppColors.favorite : AppColors.text,
            ),
          ),
          const SizedBox(width: 8),
          Text(isFavorite ? 'Favorito' : 'Favoritar', style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap,
      this.autofocus = false, this.primary = true});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool autofocus;
  final bool primary;

  @override
  Widget build(BuildContext context) => FocusableTile(
        autofocus: autofocus,
        onTap: onTap,
        color: primary ? AppColors.accent : AppColors.surfaceHigh,
        foreground: primary ? AppColors.onAccent : AppColors.text,
        focusScale: 1.03,
        borderRadius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 13),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          ],
        ),
      );
}

class _MovieBody extends StatelessWidget {
  const _MovieBody({required this.state, required this.bloc, required this.onPlay, this.compact = false});

  final DetailState state;
  final DetailBloc bloc;
  final ValueChanged<bool> onPlay;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final movie = state.movie!;
    final progress = state.movieProgress;
    final resumable = progress?.isResumable ?? false;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Header(
            item: movie.item,
            genre: movie.genre,
            description: movie.description,
            duration: movie.duration,
            cast: movie.cast,
            director: movie.director,
            compact: compact,
          ),
          const SizedBox(height: 28),
          if (resumable) ...[
            FadeRise(
              index: 5,
              child: Row(
                children: [
                  Expanded(child: GrowBar(value: progress!.percent)),
                  const SizedBox(width: 12),
                  Text('${formatDuration(progress.position)} de ${formatDuration(progress.duration)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
          FadeRise(
            index: 6,
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (resumable)
                  _ActionButton(
                    icon: Icons.play_arrow_rounded,
                    label: 'Continuar de ${formatDuration(progress!.position)}',
                    autofocus: true,
                    onTap: () => onPlay(true),
                  ),
                _ActionButton(
                  icon: resumable ? Icons.replay_rounded : Icons.play_arrow_rounded,
                  label: resumable ? 'Do início' : 'Assistir',
                  primary: !resumable,
                  autofocus: !resumable,
                  onTap: () => onPlay(false),
                ),
                _FavoriteButton(
                  isFavorite: state.isFavorite,
                  onTap: () => bloc.add(const DetailFavoriteToggled()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SeriesBody extends StatelessWidget {
  const _SeriesBody({required this.state, required this.bloc, required this.onPlay, this.compact = false});

  final DetailState state;
  final DetailBloc bloc;
  final ValueChanged<Episode> onPlay;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final series = state.series!;
    final resume = state.resumeEpisode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(
          item: series.item,
          genre: series.genre,
          description: series.description,
          cast: series.cast,
          compact: compact,
        ),
        const SizedBox(height: 22),
        FadeRise(
          index: 5,
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (series.allEpisodes.isNotEmpty)
                _ActionButton(
                  icon: Icons.play_arrow_rounded,
                  label: resume != null ? 'Continuar ${resume.label}' : 'Assistir T1 E1',
                  autofocus: true,
                  onTap: () => onPlay(resume ?? series.allEpisodes.first),
                ),
              _FavoriteButton(
                isFavorite: state.isFavorite,
                onTap: () => bloc.add(const DetailFavoriteToggled()),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (series.seasons.isEmpty)
          const Text('Nenhum episódio disponível', style: TextStyle(color: AppColors.textMuted))
        else ...[
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final s in series.seasons)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FocusableTile(
                      onTap: () => bloc.add(DetailSeasonSelected(s.number)),
                      color: s.number == state.selectedSeason ? AppColors.text : AppColors.surfaceHigh,
                      foreground: s.number == state.selectedSeason ? AppColors.background : AppColors.text,
                      borderRadius: 999,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                      child: Text(s.name ?? 'Temporada ${s.number}',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: FocusTraversalGroup(
              child: ListView.builder(
                key: ValueKey(state.selectedSeason),
                padding: const EdgeInsets.only(bottom: 16),
                itemCount: state.seasonEpisodes.length,
                itemBuilder: (context, i) {
                  final ep = state.seasonEpisodes[i];
                  final p = state.episodeProgress[ep.id];
                  return FadeRise(
                    index: i,
                    offset: 14,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _EpisodeTile(episode: ep, progress: p, compact: compact, onTap: () => onPlay(ep)),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _EpisodeTile extends StatelessWidget {
  const _EpisodeTile({required this.episode, required this.progress, required this.compact, required this.onTap});

  final Episode episode;
  final WatchProgress? progress;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ep = episode;
    final p = progress;
    return FocusableTile(
      onTap: onTap,
      borderRadius: 16,
      padding: const EdgeInsets.all(8),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: compact ? 104 : 150,
              height: compact ? 58 : 84,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: AppColors.surfaceHigh,
                    child: NetworkLogo(url: ep.image, fit: BoxFit.cover, placeholderIcon: Icons.movie),
                  ),
                  if (p != null)
                    Positioned(
                      left: 6,
                      right: 6,
                      bottom: 6,
                      child: GrowBar(value: p.percent, height: 3, trackColor: const Color(0x8C121016)),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(width: compact ? 12 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${ep.label} — ${ep.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                if (ep.plot != null) ...[
                  const SizedBox(height: 3),
                  Text(ep.plot!, maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, height: 1.4, color: AppColors.textSecondary)),
                ],
              ],
            ),
          ),
          if (ep.duration != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text('${ep.duration!.inMinutes} min',
                  style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ),
          if (p?.isFinished ?? false)
            const Padding(
              padding: EdgeInsets.only(left: 8, right: 4),
              child: Icon(Icons.check_circle_rounded, size: 18, color: AppColors.accent),
            ),
        ],
      ),
    );
  }
}
