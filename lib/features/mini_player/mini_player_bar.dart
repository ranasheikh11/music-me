import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../core/theme/app_theme.dart';
import '../../state/library_controller.dart';
import '../../state/player_controller.dart';
import '../../widgets/track_tile.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/wave_bars.dart';
import '../player/player_page.dart';

/// Floating pill that shows what's playing, with a live wave. Tap to expand.
class MiniPlayerBar extends ConsumerWidget {
  const MiniPlayerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(playerProvider);
    final track = s.current;
    final c = ref.read(playerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 460;
    final liked = track != null && ref.watch(libraryProvider.select((l) => l.isLiked(track)));

    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: track == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: GlassCard(
                    radius: 40,
                    onTap: () => openPlayer(context),
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                          child: Row(
                            children: [
                              CoverArt(track: track, size: 48, radius: 24),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(track.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                                    Text(s.error ?? track.displayArtist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: s.error != null ? cs.error : context.tokens.muted)),
                                  ],
                                ),
                              ),
                              if (!compact) Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: WaveBars(active: s.playing, bars: 5, width: 24, height: 20)),
                              if (!compact) IconButton(tooltip: liked ? 'Remove from liked' : 'Like', visualDensity: VisualDensity.compact, onPressed: () => ref.read(libraryProvider.notifier).toggleLike(track), icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 21, color: liked ? const Color(0xFFFF5C8A) : context.tokens.muted)),
                              IconButton(tooltip: 'Previous', visualDensity: VisualDensity.compact, onPressed: c.previous, icon: const Icon(Icons.skip_previous_rounded)),
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primary),
                                child: s.loading
                                    ? const Padding(padding: EdgeInsets.all(13), child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                                    : IconButton(tooltip: s.playing ? 'Pause' : 'Play', onPressed: c.togglePlay, icon: Icon(s.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: cs.onPrimary)),
                              ),
                              IconButton(tooltip: 'Next', visualDensity: VisualDensity.compact, onPressed: c.next, icon: const Icon(Icons.skip_next_rounded)),
                              if (!compact) TrackMenu(track: track, compact: true),
                              if (!compact) IconButton(tooltip: 'Close player', visualDensity: VisualDensity.compact, onPressed: c.stop, icon: const Icon(Icons.close_rounded, size: 20)),
                            ],
                          ),
                        ),
                        Positioned(left: 24, right: 24, bottom: 0, child: _MiniProgress()),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _MiniProgress extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(playerProvider.select((s) => s.duration)).inMilliseconds;
    final p = ref.watch(positionProvider).value?.inMilliseconds ?? 0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(value: d > 0 ? (p / d).clamp(0, 1).toDouble() : 0, minHeight: 2.5, backgroundColor: Colors.transparent),
    );
  }
}
