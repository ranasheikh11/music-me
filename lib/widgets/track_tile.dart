import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/format.dart';
import '../data/models/track.dart';
import '../state/library_controller.dart';
import '../state/player_controller.dart';
import 'common.dart';
import 'cover_art.dart';
import 'wave_bars.dart';

class TrackTile extends ConsumerWidget {
  const TrackTile({super.key, required this.track, required this.onPlay, this.trailing, this.showHeart = true, this.onRemove});

  final Track track;
  final VoidCallback onPlay;
  final Widget? trailing;
  final bool showHeart;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final isCurrent = ref.watch(playerProvider.select((s) => s.current?.id == track.id));
    final playing = ref.watch(playerProvider.select((s) => s.playing));
    final liked = ref.watch(libraryProvider.select((s) => s.isLiked(track)));
    final wide = MediaQuery.sizeOf(context).width >= 700;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 2),
      decoration: BoxDecoration(
        color: isCurrent ? cs.primaryContainer.withValues(alpha: 0.6) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusM),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusM),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppTokens.radiusM),
          hoverColor: cs.primary.withValues(alpha: 0.06),
          onTap: onPlay,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    CoverArt(track: track, size: 50, radius: 10),
                    if (isCurrent)
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(10)),
                        child: Center(child: WaveBars(active: playing, color: Colors.white, bars: 4, width: 22, height: 18)),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(track.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: isCurrent ? cs.primary : null)),
                      const SizedBox(height: 2),
                      Text(track.displayArtist, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.tokens.muted, fontSize: 13)),
                    ],
                  ),
                ),
                if (wide && track.durationMs > 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(formatDuration(track.duration), style: TextStyle(color: context.tokens.muted, fontSize: 13)),
                  ),
                if (showHeart)
                  IconButton(
                    tooltip: liked ? 'Remove from liked' : 'Like',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => ref.read(libraryProvider.notifier).toggleLike(track),
                    icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: liked ? const Color(0xFFFF5C8A) : context.tokens.muted),
                  ),
                ?trailing,
                TrackMenu(track: track, onRemove: onRemove),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TrackMenu extends ConsumerWidget {
  const TrackMenu({super.key, required this.track, this.onRemove, this.compact = false, this.color});
  final Track track;
  final VoidCallback? onRemove;
  final bool compact;
  final Color? color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PopupMenuButton<String>(
      tooltip: 'More',
      padding: compact ? EdgeInsets.zero : const EdgeInsets.all(8),
      iconSize: compact ? 20 : 24,
      constraints: compact ? const BoxConstraints(minWidth: 30, minHeight: 30) : null,
      icon: Icon(Icons.more_vert_rounded, color: color ?? context.tokens.muted),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: (v) {
        final p = ref.read(playerProvider.notifier);
        switch (v) {
          case 'next':
            p.playNext(track);
            toast(context, 'Playing next: ${track.displayTitle}');
          case 'queue':
            p.addToQueue(track);
            toast(context, 'Added to queue');
          case 'playlist':
            showAddToPlaylist(context, ref, track);
          case 'remove':
            onRemove?.call();
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: 'next', child: ListTile(dense: true, leading: Icon(Icons.playlist_play_rounded), title: Text('Play next'))),
        const PopupMenuItem(value: 'queue', child: ListTile(dense: true, leading: Icon(Icons.queue_music_rounded), title: Text('Add to queue'))),
        const PopupMenuItem(value: 'playlist', child: ListTile(dense: true, leading: Icon(Icons.playlist_add_rounded), title: Text('Add to playlist'))),
        if (onRemove != null)
          const PopupMenuItem(value: 'remove', child: ListTile(dense: true, leading: Icon(Icons.remove_circle_outline_rounded), title: Text('Remove from this list'))),
      ],
    );
  }
}
