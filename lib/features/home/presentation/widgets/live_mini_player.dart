import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/motion.dart';
import '../../../player/domain/services/media_engine.dart';
import '../../../player/presentation/bloc/player_bloc.dart';
import '../../../player/presentation/widgets/video_surface.dart';

/// Canal ao vivo tocando em miniatura acima da barra de abas: dá para seguir
/// navegando. Tocar no vídeo ou no nome abre em tela cheia.
class LiveMiniPlayer extends StatelessWidget {
  const LiveMiniPlayer({
    super.key,
    required this.engine,
    required this.bloc,
    required this.title,
    required this.subtitle,
    required this.onOpen,
    required this.onClose,
  });

  final MediaEngine engine;
  final PlayerBloc bloc;
  final String title;
  final String? subtitle;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Color(0x73000000), blurRadius: 40, offset: Offset(0, 18))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: 68,
              padding: const EdgeInsets.fromLTRB(8, 8, 6, 8),
              color: const Color(0xE024202B),
              child: Row(
                children: [
                  Pressable(
                    onTap: onOpen,
                    semanticLabel: 'Abrir em tela cheia',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 84,
                        height: 52,
                        child: ColoredBox(
                          color: Colors.black,
                          child: VideoSurface(engine: engine, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onOpen,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const LiveDot(size: 6),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  'AO VIVO · $title',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                    color: AppColors.live,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 3),
                            Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  BlocBuilder<PlayerBloc, PlayerState>(
                    bloc: bloc,
                    buildWhen: (a, b) => a.playing != b.playing || a.buffering != b.buffering,
                    builder: (_, s) => Pressable(
                      onTap: () => bloc.add(const PlayerTogglePlay()),
                      semanticLabel: s.playing ? 'Pausar' : 'Tocar',
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(color: AppColors.text, shape: BoxShape.circle),
                        child: s.buffering
                            ? const Padding(
                                padding: EdgeInsets.all(13),
                                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.background),
                              )
                            : Icon(s.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                color: AppColors.background, size: 24),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: onClose,
                    tooltip: 'Fechar',
                    icon: const Icon(Icons.close_rounded, color: AppColors.textSecondary, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
