import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/focusable_tile.dart';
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
            autofocus: true,
            onTap: () => Navigator.of(ctx).pop(true),
            child: Text('Continuar de ${formatDuration(progress.position)}'),
          ),
          FocusableTile(
            onTap: () => Navigator.of(ctx).pop(false),
            child: const Text('Do início'),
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
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(),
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
          final backdrop = state.movie?.backdrop ?? state.series?.backdrop;
          return Stack(
            fit: StackFit.expand,
            children: [
              if (backdrop != null)
                Opacity(
                  opacity: 0.35,
                  child: NetworkLogo(url: backdrop, fit: BoxFit.cover),
                ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [AppColors.background, Color(0xAA05061B)],
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(48, 56, 48, 24),
                  child: state.series != null
                      ? _SeriesBody(state: state, bloc: _bloc, onPlay: _playEpisode)
                      : _MovieBody(
                          state: state,
                          bloc: _bloc,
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

class _Header extends StatelessWidget {
  const _Header({required this.item, required this.genre, required this.description,
      this.duration, this.cast, this.director});

  final VodItem item;
  final String? genre;
  final String? description;
  final Duration? duration;
  final String? cast;
  final String? director;

  @override
  Widget build(BuildContext context) {
    final meta = [
      ?item.year,
      if (item.rating != null) '★ ${item.rating!.toStringAsFixed(1)}',
      if (duration != null) '${duration!.inMinutes} min',
      ?genre,
    ].join('   •   ');
    const label = TextStyle(color: AppColors.textSecondary);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 200,
            height: 300,
            child: NetworkLogo(url: item.poster, fit: BoxFit.cover, placeholderIcon: Icons.movie),
          ),
        ),
        const SizedBox(width: 32),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.name, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              if (meta.isNotEmpty) Text(meta, style: label),
              const SizedBox(height: 16),
              if (description != null)
                Text(description!, maxLines: 6, overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, height: 1.4)),
              const SizedBox(height: 12),
              if (director != null) Text('Direção: $director', style: label),
              if (cast != null)
                Text('Elenco: $cast', maxLines: 2, overflow: TextOverflow.ellipsis, style: label),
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
  Widget build(BuildContext context) => FocusableTile(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isFavorite ? Icons.star : Icons.star_border),
            const SizedBox(width: 8),
            Text(isFavorite ? 'Favorito' : 'Favoritar'),
          ],
        ),
      );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.icon, required this.label, required this.onTap,
      this.autofocus = false});

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => FocusableTile(
        autofocus: autofocus,
        onTap: onTap,
        color: AppColors.menuCardActive,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [Icon(icon), const SizedBox(width: 8), Text(label)],
        ),
      );
}

class _MovieBody extends StatelessWidget {
  const _MovieBody({required this.state, required this.bloc, required this.onPlay});

  final DetailState state;
  final DetailBloc bloc;
  final ValueChanged<bool> onPlay;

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
          ),
          const SizedBox(height: 28),
          if (resumable) ...[
            LinearProgressIndicator(value: progress!.percent, color: AppColors.accent),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              if (resumable)
                _ActionButton(
                  icon: Icons.play_arrow,
                  label: 'Continuar de ${formatDuration(progress!.position)}',
                  autofocus: true,
                  onTap: () => onPlay(true),
                ),
              _ActionButton(
                icon: resumable ? Icons.replay : Icons.play_arrow,
                label: resumable ? 'Do início' : 'Assistir',
                autofocus: !resumable,
                onTap: () => onPlay(false),
              ),
              _FavoriteButton(
                isFavorite: state.isFavorite,
                onTap: () => bloc.add(const DetailFavoriteToggled()),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SeriesBody extends StatelessWidget {
  const _SeriesBody({required this.state, required this.bloc, required this.onPlay});

  final DetailState state;
  final DetailBloc bloc;
  final ValueChanged<Episode> onPlay;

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
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            if (series.allEpisodes.isNotEmpty)
              _ActionButton(
                icon: Icons.play_arrow,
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
        const SizedBox(height: 20),
        if (series.seasons.isEmpty)
          const Text('Nenhum episódio disponível', style: TextStyle(color: Colors.white54))
        else ...[
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final s in series.seasons)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FocusableTile(
                      selected: s.number == state.selectedSeason,
                      onTap: () => bloc.add(DetailSeasonSelected(s.number)),
                      child: Text(s.name ?? 'Temporada ${s.number}'),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: FocusTraversalGroup(
              child: ListView.builder(
                itemCount: state.seasonEpisodes.length,
                itemBuilder: (context, i) {
                  final ep = state.seasonEpisodes[i];
                  final p = state.episodeProgress[ep.id];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: FocusableTile(
                      onTap: () => onPlay(ep),
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: SizedBox(
                              width: 140,
                              height: 78,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  ColoredBox(
                                    color: Colors.black26,
                                    child: NetworkLogo(url: ep.image, fit: BoxFit.cover,
                                        placeholderIcon: Icons.movie),
                                  ),
                                  if (p != null)
                                    Align(
                                      alignment: Alignment.bottomCenter,
                                      child: LinearProgressIndicator(
                                        value: p.percent,
                                        minHeight: 4,
                                        color: AppColors.accent,
                                        backgroundColor: Colors.black54,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${ep.label} — ${ep.title}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontWeight: FontWeight.w600)),
                                if (ep.plot != null)
                                  Text(ep.plot!, maxLines: 2, overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 12)),
                              ],
                            ),
                          ),
                          if (ep.duration != null)
                            Text('${ep.duration!.inMinutes} min',
                                style: const TextStyle(fontSize: 12)),
                          if (p?.isFinished ?? false)
                            const Padding(
                              padding: EdgeInsets.only(left: 8),
                              child: Icon(Icons.check_circle, size: 18),
                            ),
                        ],
                      ),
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
