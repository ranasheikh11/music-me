import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../core/theme/app_theme.dart';
import '../../state/player_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/wave_bars.dart';

/// Reorderable "Up next" list. Drag to reorder, swipe the × to remove.
class QueueList extends ConsumerWidget {
  const QueueList({super.key, this.shrinkWrap = false});
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(playerProvider);
    final ctrl = ref.read(playerProvider.notifier);
    final cs = Theme.of(context).colorScheme;

    if (s.queue.isEmpty) {
      return const EmptyState(icon: Icons.queue_music_rounded, title: 'Nothing queued yet', message: 'Play something and it will show up here. Add more with "Play next".');
    }

    return ReorderableListView.builder(
      shrinkWrap: shrinkWrap,
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      itemCount: s.queue.length,
      onReorderItem: ctrl.reorderQueue,
      itemBuilder: (context, i) {
        final t = s.queue[i];
        final current = i == s.index;
        return Container(
          key: ValueKey('$i-${t.id}'),
          margin: const EdgeInsets.symmetric(vertical: 2),
          decoration: BoxDecoration(
            color: current ? cs.primaryContainer.withValues(alpha: 0.7) : Colors.transparent,
            borderRadius: BorderRadius.circular(AppTokens.radiusM),
          ),
          child: ListTile(
            dense: true,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radiusM)),
            onTap: () => ctrl.skipTo(i),
            leading: Stack(
              alignment: Alignment.center,
              children: [
                CoverArt(track: t, size: 44, radius: 10),
                if (current)
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: Colors.black38, borderRadius: BorderRadius.circular(10)),
                    child: Center(child: WaveBars(active: s.playing, color: Colors.white, bars: 4, width: 18, height: 16)),
                  ),
              ],
            ),
            title: Text(t.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, color: current ? cs.primary : null)),
            subtitle: Text(t.displayArtist, maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!current)
                  IconButton(visualDensity: VisualDensity.compact, tooltip: 'Remove', icon: const Icon(Icons.close_rounded, size: 20), onPressed: () => ctrl.removeFromQueue(i)),
                ReorderableDragStartListener(index: i, child: Padding(padding: const EdgeInsets.all(8), child: Icon(Icons.drag_handle_rounded, color: context.tokens.muted))),
              ],
            ),
          ),
        );
      },
    );
  }
}

Future<void> showQueueSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.95,
        minChildSize: 0.4,
        builder: (ctx, scroll) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Align(alignment: Alignment.centerLeft, child: Text('Up next', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
            ),
            const Expanded(child: QueueList()),
          ],
        ),
      ),
    );
