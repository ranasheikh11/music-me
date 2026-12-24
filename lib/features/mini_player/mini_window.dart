import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../services/desktop.dart';
import '../../state/library_controller.dart';
import '../../state/player_controller.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/marquee_text.dart';
import '../../widgets/sky_background.dart';
import '../../widgets/track_tile.dart';

/// The small always-on-top window. Drag anywhere to move it.
/// Quiet by default (slightly see-through, extra buttons hidden) so it never
/// gets in the way of other work; hover to bring it fully to life.
class MiniWindow extends ConsumerStatefulWidget {
  const MiniWindow({super.key});

  @override
  ConsumerState<MiniWindow> createState() => _MiniWindowState();
}

class _MiniWindowState extends ConsumerState<MiniWindow> {
  bool _hover = false;

  @override
  void initState() {
    super.initState();
    windowManager.setOpacity(0.92);
  }

  @override
  void dispose() {
    windowManager.setOpacity(1);
    super.dispose();
  }

  void _setHover(bool v) {
    if (_hover == v) return;
    setState(() => _hover = v);
    windowManager.setOpacity(v ? 1 : 0.92);
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(playerProvider);
    final c = ref.read(playerProvider.notifier);
    final desktop = ref.read(desktopProvider.notifier);
    final t = s.current;
    final cs = Theme.of(context).colorScheme;
    final liked = t != null && ref.watch(libraryProvider.select((l) => l.isLiked(t)));

    Widget tiny(String tip, IconData icon, VoidCallback onTap, {Color? color}) => Tooltip(
          message: tip,
          child: InkResponse(onTap: onTap, radius: 14, child: Padding(padding: const EdgeInsets.all(3), child: Icon(icon, size: 16, color: color ?? context.tokens.muted))),
        );

    return Scaffold(
      body: MouseRegion(
        onEnter: (_) => _setHover(true),
        onExit: (_) => _setHover(false),
        child: SkyBackground(
          child: DragToMoveArea(
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 13),
                  child: Row(
                    children: [
                      CoverArt(track: t, size: 60, radius: 12),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            MarqueeText(t?.displayTitle ?? 'Nothing playing', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, letterSpacing: -0.1)),
                            const SizedBox(height: 2),
                            MarqueeText(t?.displayArtist ?? 'Pick a song in the full window', style: TextStyle(fontSize: 12, color: context.tokens.muted)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Row(
                          children: [
                            IconButton(visualDensity: VisualDensity.compact, iconSize: 22, tooltip: 'Previous', onPressed: c.previous, icon: const Icon(Icons.skip_previous_rounded)),
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primary),
                              child: s.loading
                                  ? Padding(padding: const EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2.4, color: cs.onPrimary))
                                  : IconButton(padding: EdgeInsets.zero, tooltip: s.playing ? 'Pause' : 'Play', onPressed: c.togglePlay, icon: Icon(s.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: cs.onPrimary)),
                            ),
                            IconButton(visualDensity: VisualDensity.compact, iconSize: 22, tooltip: 'Next', onPressed: c.next, icon: const Icon(Icons.skip_next_rounded)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                // hover-only actions, top right
                Positioned(
                  top: 6,
                  right: 8,
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 160),
                    opacity: _hover ? 1 : 0,
                    child: IgnorePointer(
                      ignoring: !_hover,
                      child: Row(
                        children: [
                          if (t != null) tiny(liked ? 'Remove from liked' : 'Like', liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, () => ref.read(libraryProvider.notifier).toggleLike(t), color: liked ? const Color(0xFFFF5C8A) : null),
                          if (t != null) SizedBox(width: 22, height: 22, child: TrackMenu(track: t, compact: true)),
                          tiny('Open full window', Icons.open_in_full_rounded, desktop.exitMini),
                          tiny('Close player', Icons.close_rounded, () async {
                            await c.stop();
                            await desktop.exitMini();
                          }),
                        ],
                      ),
                    ),
                  ),
                ),
                const Positioned(left: 0, right: 0, bottom: 0, child: _Progress()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Progress extends ConsumerWidget {
  const _Progress();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(playerProvider.select((s) => s.duration)).inMilliseconds;
    final p = ref.watch(positionProvider).value?.inMilliseconds ?? 0;
    return LinearProgressIndicator(value: d > 0 ? (p / d).clamp(0, 1).toDouble() : 0, minHeight: 3, backgroundColor: Colors.transparent);
  }
}
