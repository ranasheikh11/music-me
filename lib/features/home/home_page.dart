import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models/track.dart';
import '../../data/sample_catalog.dart';
import '../../state/library_controller.dart';
import '../../state/providers.dart';
import '../../state/player_controller.dart';
import '../../state/nav.dart';
import '../../state/taste.dart';
import '../../state/trending.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/page_header.dart';
import '../../widgets/track_tile.dart';
import '../../widgets/wave_bars.dart';
import '../library/playlist_page.dart';

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lib = ref.watch(libraryProvider);
    final player = ref.read(playerProvider.notifier);
    final now = DateTime.now();

    final picks = <_QuickItem>[
      if (lib.liked.isNotEmpty)
        _QuickItem(
          title: 'Liked songs',
          subtitle: '${lib.liked.length} ${lib.liked.length == 1 ? 'song' : 'songs'}',
          leading: const DecoratedBox(
            decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFFF9DB8), Color(0xFFF0508A)])),
            child: Center(child: Icon(Icons.favorite_rounded, color: Colors.white, size: 24)),
          ),
          onTap: () => player.playQueue(lib.liked),
        ),
      for (final p in lib.playlists.take(5))
        _QuickItem(
          title: p.name,
          subtitle: '${p.tracks.length} ${p.tracks.length == 1 ? 'song' : 'songs'}',
          leading: p.tracks.isNotEmpty
              ? CoverArt(track: p.tracks.first, radius: 0)
              : DecoratedBox(decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer), child: Icon(Icons.queue_music_rounded, color: Theme.of(context).colorScheme.primary)),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PlaylistPage(id: p.id))),
        ),
    ];

    return PageBody(
      child: ListView(
        controller: ref.watch(homeScrollProvider),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          PageHeader(eyebrow: '${_weekdays[now.weekday - 1]}, ${_months[now.month - 1]} ${now.day}', title: greeting()),
          const SizedBox(height: 10),
          const _Hero(),
          if (picks.isNotEmpty) ...[
            const SizedBox(height: 22),
            _QuickGrid(items: picks),
          ],
          const _MadeForYou(),
          if (lib.history.isNotEmpty) ...[
            const SectionHeader('Recently played', subtitle: 'Pick up where you left off'),
            _HorizontalTracks(tracks: lib.history.take(14).toList()),
          ],
          for (final c in ref.watch(tasteCategoriesProvider)) _CategoryShelf(cat: c, hideHeard: true),
          for (final c in homeCategories()) _CategoryShelf(cat: c),
          if (!ref.watch(remoteProvider).canSearch) ...[
            const SectionHeader('Demo tracks', subtitle: 'Connect the backend in Settings for trending, popular and more'),
            _HorizontalTracks(tracks: sampleCatalog),
          ],
        ],
      ),
    );
  }
}

/// Featured card: the cover itself sets the mood (blurred backdrop + crisp art).
class _Hero extends ConsumerWidget {
  const _Hero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trending = ref.watch(trendingProvider).value ?? const <Track>[];
    final queue = trending.isNotEmpty ? trending : sampleCatalog;
    final t = queue.first;
    final player = ref.read(playerProvider.notifier);
    final liked = ref.watch(libraryProvider.select((l) => l.isLiked(t)));
    final isCurrent = ref.watch(playerProvider.select((s) => s.current?.id == t.id && s.playing));

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 600;
      final hue = t.hue;
      final base = HSLColor.fromAHSL(1, hue, 0.55, 0.28).toColor();
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppTokens.radiusL),
        child: Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: base)),
            if (t.coverUrl != null)
              Positioned.fill(
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(sigmaX: 40, sigmaY: 40, tileMode: TileMode.clamp),
                  child: Transform.scale(scale: 1.6, child: Image.network(t.coverUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink())),
                ),
              ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: [Colors.black.withValues(alpha: 0.62), Colors.black.withValues(alpha: 0.28)])),
              ),
            ),
            Padding(
              padding: EdgeInsets.all(wide ? 28 : 22),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(trending.isNotEmpty ? 'FEATURED  \u00b7  TRENDING' : 'DEMO MIX', style: const TextStyle(color: Colors.white70, fontSize: 11.5, letterSpacing: 1.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        Text(t.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: wide ? 32 : 25, fontWeight: FontWeight.w800, letterSpacing: -1, height: 1.08)),
                        const SizedBox(height: 6),
                        Text(t.displayArtist, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 15)),
                        const SizedBox(height: 22),
                        Row(
                          children: [
                            FilledButton.icon(
                              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF0B2540)),
                              onPressed: () => isCurrent ? player.togglePlay() : player.playQueue(queue),
                              icon: Icon(isCurrent ? Icons.pause_rounded : Icons.play_arrow_rounded),
                              label: Text(isCurrent ? 'Pause' : 'Play'),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              tooltip: liked ? 'Remove from liked' : 'Like',
                              onPressed: () => ref.read(libraryProvider.notifier).toggleLike(t),
                              icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: liked ? const Color(0xFFFF7BA3) : Colors.white),
                              style: IconButton.styleFrom(side: const BorderSide(color: Colors.white38), fixedSize: const Size(46, 46)),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              tooltip: 'Shuffle all',
                              onPressed: () => player.shufflePlay(queue),
                              icon: const Icon(Icons.shuffle_rounded, color: Colors.white),
                              style: IconButton.styleFrom(side: const BorderSide(color: Colors.white38), fixedSize: const Size(46, 46)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (wide) ...[
                    const SizedBox(width: 28),
                    CoverArt(track: t, size: 172, radius: 18, shadow: true),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _QuickItem {
  const _QuickItem({required this.title, required this.subtitle, required this.leading, required this.onTap});
  final String title;
  final String subtitle;
  final Widget leading;
  final VoidCallback onTap;
}

/// Compact shortcut tiles (liked songs + playlists).
class _QuickGrid extends StatelessWidget {
  const _QuickGrid({required this.items});
  final List<_QuickItem> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 860 ? 3 : (c.maxWidth >= 520 ? 2 : 1);
      const gap = 12.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(spacing: gap, runSpacing: gap, children: [for (final i in items) SizedBox(width: w, child: _QuickTile(item: i))]);
    });
  }
}

class _QuickTile extends StatefulWidget {
  const _QuickTile({required this.item});
  final _QuickItem item;

  @override
  State<_QuickTile> createState() => _QuickTileState();
}

class _QuickTileState extends State<_QuickTile> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: widget.item.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 64,
          decoration: BoxDecoration(
            color: _hover ? Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.75) : t.card,
            borderRadius: BorderRadius.circular(AppTokens.radiusS),
            border: Border.all(color: t.cardBorder),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              SizedBox(width: 64, height: 64, child: widget.item.leading),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.item.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                    Text(widget.item.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: t.muted, fontSize: 12.5)),
                  ],
                ),
              ),
              AnimatedOpacity(
                duration: const Duration(milliseconds: 160),
                opacity: _hover ? 1 : 0,
                child: Padding(padding: const EdgeInsets.only(right: 14), child: Icon(Icons.play_circle_fill_rounded, size: 30, color: Theme.of(context).colorScheme.primary)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shared shelf chrome: skeleton while loading, retry on error, row of cards when ready.
class _Shelf extends ConsumerWidget {
  const _Shelf({required this.title, required this.subtitle, required this.async, required this.onRetry});
  final String title;
  final String subtitle;
  final AsyncValue<List<Track>> async;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return async.when(
      loading: () => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader(title, subtitle: 'Loading\u2026'),
        SizedBox(
          height: 214,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: 6,
            separatorBuilder: (_, _) => const SizedBox(width: 16),
            itemBuilder: (_, _) => Container(width: 160, decoration: BoxDecoration(color: context.tokens.card, borderRadius: BorderRadius.circular(AppTokens.radiusM))),
          ),
        ),
      ]),
      error: (_, _) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: GlassCard(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            const Icon(Icons.cloud_off_rounded),
            const SizedBox(width: 12),
            Expanded(child: Text("Couldn't load ${title.toLowerCase()}. Is the backend running?")),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ]),
        ),
      ),
      data: (tracks) => tracks.isEmpty
          ? const SizedBox.shrink()
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SectionHeader(title, subtitle: subtitle, trailing: TextButton.icon(onPressed: () => ref.read(playerProvider.notifier).playQueue(tracks), icon: const Icon(Icons.play_arrow_rounded, size: 20), label: const Text('Play all'))),
              _HorizontalTracks(tracks: tracks),
            ]),
    );
  }
}

class _CategoryShelf extends ConsumerWidget {
  const _CategoryShelf({required this.cat, this.hideHeard = false});
  final HomeCategory cat;
  final bool hideHeard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(remoteProvider).canSearch) return const SizedBox.shrink();
    var async = ref.watch(categoryProvider(cat));
    if (hideHeard) {
      final heard = heardIds(ref.read(libraryProvider));
      async = async.whenData((l) => l.where((t) => !heard.contains(t.id)).toList());
    }
    return _Shelf(title: cat.title, subtitle: cat.subtitle, async: async, onRetry: () => ref.invalidate(categoryProvider(cat)));
  }
}

/// A blend of everything the user's searches and plays point to.
class _MadeForYou extends ConsumerWidget {
  const _MadeForYou();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(remoteProvider).canSearch || ref.watch(tasteCategoriesProvider).isEmpty) return const SizedBox.shrink();
    return _Shelf(title: 'Made for you', subtitle: 'Picked from what you search and play', async: ref.watch(madeForYouProvider), onRetry: () => ref.invalidate(madeForYouProvider));
  }
}

class _HorizontalTracks extends ConsumerWidget {
  const _HorizontalTracks({required this.tracks});
  final List<Track> tracks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SizedBox(
      height: 214,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        itemCount: tracks.length,
        separatorBuilder: (_, _) => const SizedBox(width: 16),
        itemBuilder: (_, i) => SizedBox(width: 160, child: TrackCard(track: tracks[i], onTap: () => ref.read(playerProvider.notifier).playQueue(tracks, start: i))),
      ),
    );
  }
}

class TrackCard extends ConsumerStatefulWidget {
  const TrackCard({super.key, required this.track, required this.onTap});
  final Track track;
  final VoidCallback onTap;

  @override
  ConsumerState<TrackCard> createState() => _TrackCardState();
}

class _TrackCardState extends ConsumerState<TrackCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final cs = Theme.of(context).colorScheme;
    final isCurrent = ref.watch(playerProvider.select((s) => s.current?.id == track.id));
    final playing = ref.watch(playerProvider.select((s) => s.playing));
    final liked = ref.watch(libraryProvider.select((l) => l.isLiked(track)));
    final touch = defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android;
    final showHeart = _hover || liked || touch;

    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: AnimatedScale(
                scale: _hover ? 1.025 : 1,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppTokens.radiusM), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: _hover ? 0.22 : 0.1), blurRadius: _hover ? 22 : 10, offset: Offset(0, _hover ? 10 : 4))]),
                      child: CoverArt(track: track, radius: AppTokens.radiusM),
                    ),
                    if (isCurrent)
                      DecoratedBox(
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.38), borderRadius: BorderRadius.circular(AppTokens.radiusM)),
                        child: Center(child: WaveBars(active: playing, color: Colors.white, bars: 4, width: 26, height: 22)),
                      ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 150),
                        opacity: showHeart ? 1 : 0,
                        child: IgnorePointer(
                          ignoring: !showHeart,
                          child: GestureDetector(
                            onTap: () => ref.read(libraryProvider.notifier).toggleLike(track),
                            child: Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.42), shape: BoxShape.circle),
                              child: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, size: 18, color: liked ? const Color(0xFFFF7BA3) : Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: AnimatedSlide(
                        duration: const Duration(milliseconds: 180),
                        offset: _hover && !isCurrent ? Offset.zero : const Offset(0, 0.35),
                        child: AnimatedOpacity(
                          duration: const Duration(milliseconds: 180),
                          opacity: _hover && !isCurrent ? 1 : 0,
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))]),
                            child: Icon(Icons.play_arrow_rounded, color: cs.onPrimary, size: 26),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(padding: const EdgeInsets.only(top: 2), child: Text(track.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: isCurrent ? cs.primary : null))),
                      const SizedBox(height: 2),
                      Text(track.displayArtist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: context.tokens.muted)),
                    ],
                  ),
                ),
                TrackMenu(track: track, compact: true),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
