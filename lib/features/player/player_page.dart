import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../services/desktop.dart';
import '../../services/web_pip.dart';
import '../../state/library_controller.dart';
import '../../state/player_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/sky_background.dart';
import '../../widgets/wave_bars.dart';
import 'lyrics_view.dart';
import 'queue_list.dart';
import 'seek_bar.dart';

void openPlayer(BuildContext context) {
  Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: true,
    transitionDuration: const Duration(milliseconds: 380),
    reverseTransitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (_, _, _) => const PlayerPage(),
    transitionsBuilder: (_, anim, _, child) => SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero).chain(CurveTween(curve: Curves.easeOutCubic)).animate(anim),
      child: child,
    ),
  ));
}

class PlayerPage extends ConsumerWidget {
  const PlayerPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(playerProvider.select((s) => s.current));
    final hue = track?.hue ?? 200;
    final glow = HSLColor.fromAHSL(1, hue, 0.9, 0.6).toColor();

    return Scaffold(
      body: SkyBackground(
        child: Stack(
          fit: StackFit.expand,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 600),
              decoration: BoxDecoration(
                gradient: RadialGradient(center: const Alignment(0, -0.7), radius: 1.1, colors: [glow.withValues(alpha: 0.28), glow.withValues(alpha: 0)]),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(builder: (context, c) {
                final wide = c.maxWidth >= 900;
                final top = _TopBar(showQueue: !wide);
                if (track == null) {
                  return Column(children: [top, const Expanded(child: EmptyState(icon: Icons.graphic_eq_rounded, title: 'Quiet sky up here', message: 'Pick a song and it will appear here.'))]);
                }
                if (!wide) return Column(children: [top, const Expanded(child: _NowPlaying())]);
                return Row(
                  children: [
                    Expanded(flex: 6, child: Column(children: [top, const Expanded(child: _NowPlaying())])),
                    Expanded(
                      flex: 4,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(0, 12, 24, 24),
                        child: const GlassCard(radius: AppTokens.radiusL, child: _SidePanel()),
                      ),
                    ),
                  ],
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidePanel extends StatefulWidget {
  const _SidePanel();
  @override
  State<_SidePanel> createState() => _SidePanelState();
}

class _SidePanelState extends State<_SidePanel> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('Up next'), icon: Icon(Icons.queue_music_rounded)),
              ButtonSegment(value: 1, label: Text('Lyrics'), icon: Icon(Icons.lyrics_rounded)),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        Expanded(child: _tab == 0 ? const QueueList() : const LyricsView()),
      ],
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.showQueue});
  final bool showQueue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          IconButton(tooltip: 'Minimise', icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 32), onPressed: () => Navigator.of(context).maybePop()),
          Expanded(
            child: Text('NOW PLAYING', textAlign: TextAlign.center, style: TextStyle(letterSpacing: 2, fontSize: 12, fontWeight: FontWeight.w800, color: context.tokens.muted)),
          ),
          if (isDesktop)
            IconButton(tooltip: 'Mini player', icon: const Icon(Icons.picture_in_picture_alt_rounded), onPressed: () { Navigator.of(context).maybePop(); ref.read(desktopProvider.notifier).enterMini(); }),
          if (webPipSupported)
            IconButton(tooltip: 'Floating mini player', icon: const Icon(Icons.picture_in_picture_alt_rounded), onPressed: () => ref.read(webPipProvider).open()),
          showQueue ? IconButton(tooltip: 'Queue', icon: const Icon(Icons.queue_music_rounded), onPressed: () => showQueueSheet(context)) : const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _NowPlaying extends ConsumerWidget {
  const _NowPlaying();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(playerProvider);
    final track = s.current!;
    final liked = ref.watch(libraryProvider.select((l) => l.isLiked(track)));
    final muted = context.tokens.muted;

    return LayoutBuilder(builder: (context, c) {
      final art = math.max(120.0, math.min(math.min(c.maxWidth - 56, c.maxHeight * 0.44), 440.0));
      return Center(
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: 560, minHeight: c.maxHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 8),
                  AnimatedScale(
                    scale: s.playing ? 1 : 0.9,
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutBack,
                    child: CoverArt(track: track, size: art, radius: 28, shadow: true),
                  ),
                  const SizedBox(height: 28),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(track.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.4, height: 1.15)),
                              const SizedBox(height: 4),
                              Text(track.displayArtist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 16, color: muted)),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: liked ? 'Remove from liked' : 'Like',
                          iconSize: 28,
                          onPressed: () => ref.read(libraryProvider.notifier).toggleLike(track),
                          icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: liked ? const Color(0xFFFF5C8A) : muted),
                        ),
                      ],
                    ),
                  ),
                  if (s.error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(s.error!, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13)),
                    ),
                  const SizedBox(height: 8),
                  const SeekBar(),
                  const SizedBox(height: 4),
                  const _Transport(),
                  const SizedBox(height: 12),
                  const _ExtraRow(),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _Transport extends ConsumerWidget {
  const _Transport();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(playerProvider);
    final c = ref.read(playerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final muted = context.tokens.muted;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        IconButton(tooltip: 'Shuffle', onPressed: c.toggleShuffle, icon: Icon(Icons.shuffle_rounded, color: s.shuffle ? cs.primary : muted)),
        IconButton(tooltip: 'Previous', iconSize: 38, onPressed: c.previous, icon: const Icon(Icons.skip_previous_rounded)),
        GestureDetector(
          onTap: c.togglePlay,
          child: Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: context.tokens.accentGradient,
              boxShadow: [BoxShadow(color: cs.primary.withValues(alpha: 0.45), blurRadius: 26, offset: const Offset(0, 10))],
            ),
            child: s.loading
                ? const Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white))
                : AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: Icon(s.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, key: ValueKey(s.playing), size: 42, color: Colors.white),
                  ),
          ),
        ),
        IconButton(tooltip: 'Next', iconSize: 38, onPressed: c.next, icon: const Icon(Icons.skip_next_rounded)),
        IconButton(
          tooltip: switch (s.repeat) { RepeatStyle.off => 'Repeat off', RepeatStyle.all => 'Repeat all', RepeatStyle.one => 'Repeat one' },
          onPressed: c.cycleRepeat,
          icon: Icon(s.repeat == RepeatStyle.one ? Icons.repeat_one_rounded : Icons.repeat_rounded, color: s.repeat == RepeatStyle.off ? muted : cs.primary),
        ),
      ],
    );
  }
}

class _ExtraRow extends ConsumerWidget {
  const _ExtraRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(playerProvider);
    final c = ref.read(playerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 700;

    return Row(
      children: [
        IconButton(
          tooltip: s.muted ? 'Unmute' : 'Mute',
          onPressed: c.toggleMute,
          icon: Icon(s.muted || s.volume == 0 ? Icons.volume_off_rounded : s.volume < 0.5 ? Icons.volume_down_rounded : Icons.volume_up_rounded),
        ),
        if (wide) SizedBox(width: 150, child: Slider(value: s.muted ? 0 : s.volume, onChanged: c.setVolume)),
        const Spacer(),
        PopupMenuButton<int>(
          tooltip: 'Sleep timer',
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          icon: Badge(isLabelVisible: s.sleepActive, smallSize: 8, child: Icon(Icons.bedtime_rounded, color: s.sleepActive ? cs.primary : null)),
          onSelected: (m) {
            if (m == 0) {
              c.setSleepTimer(null);
              toast(context, 'Sleep timer off');
            } else if (m == -1) {
              c.setSleepTimer(null, endOfTrack: true);
              toast(context, 'Music will stop after this song. Sweet dreams 🌙');
            } else {
              c.setSleepTimer(Duration(minutes: m));
              toast(context, 'Fading out at ${formatClock(DateTime.now().add(Duration(minutes: m)))}. Sweet dreams 🌙');
            }
          },
          itemBuilder: (_) => [
            if (s.sleepActive) PopupMenuItem(value: 0, child: Text(s.sleepAt != null ? 'Turn off (until ${formatClock(s.sleepAt!)})' : 'Turn off (end of song)')),
            for (final m in [15, 30, 45, 60]) PopupMenuItem(value: m, child: Text('$m minutes')),
            const PopupMenuItem(value: -1, child: Text('End of this song')),
          ],
        ),
        PopupMenuButton<double>(
          tooltip: 'Playback speed',
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          onSelected: c.setSpeed,
          icon: Text(s.speed == 1 ? '1x' : '${s.speed}x', style: TextStyle(fontWeight: FontWeight.w800, color: s.speed == 1 ? null : cs.primary)),
          itemBuilder: (_) => [for (final v in [0.5, 0.75, 1.0, 1.25, 1.5, 2.0]) PopupMenuItem(value: v, child: Text('${v}x${v == 1 ? ' (normal)' : ''}'))],
        ),
        WaveBars(active: s.playing, bars: 5, width: 26, height: 20),
        if (MediaQuery.sizeOf(context).width < 900) IconButton(tooltip: 'Lyrics', onPressed: () => showLyricsSheet(context), icon: const Icon(Icons.lyrics_rounded)),
        if (MediaQuery.sizeOf(context).width < 900) IconButton(tooltip: 'Queue', onPressed: () => showQueueSheet(context), icon: const Icon(Icons.queue_music_rounded)),
      ],
    );
  }
}
