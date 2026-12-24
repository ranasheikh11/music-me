import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../state/library_controller.dart';
import '../../state/player_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/page_header.dart';
import '../../widgets/sky_background.dart';
import '../../widgets/track_tile.dart';
import '../mini_player/mini_player_bar.dart';

class PlaylistPage extends ConsumerWidget {
  const PlaylistPage({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matches = ref.watch(libraryProvider.select((l) => l.playlists.where((p) => p.id == id).toList()));
    final lib = ref.read(libraryProvider.notifier);
    final player = ref.read(playerProvider.notifier);

    if (matches.isEmpty) {
      return Scaffold(body: SkyBackground(child: SafeArea(child: Column(children: [Align(alignment: Alignment.centerLeft, child: BackButton()), const Expanded(child: EmptyState(icon: Icons.search_off_rounded, title: 'Playlist not found', message: 'It may have been deleted.'))]))));
    }
    final p = matches.first;

    return Scaffold(
      body: SkyBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
                child: Row(children: [
                  const BackButton(),
                  const Spacer(),
                  PopupMenuButton<String>(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    onSelected: (v) async {
                      if (v == 'rename') {
                        final n = await askName(context, title: 'Rename playlist', initial: p.name, action: 'Save');
                        if (n != null) lib.renamePlaylist(id, n);
                      } else {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text('Delete "${p.name}"?'),
                            content: const Text('The songs themselves stay safe — only this playlist goes away.'),
                            actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep it')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete'))],
                          ),
                        );
                        if (ok == true) {
                          lib.deletePlaylist(id);
                          if (context.mounted) Navigator.of(context).pop();
                        }
                      }
                    },
                    itemBuilder: (_) => const [PopupMenuItem(value: 'rename', child: Text('Rename')), PopupMenuItem(value: 'delete', child: Text('Delete playlist'))],
                  ),
                ]),
              ),
              Expanded(
                child: PageBody(
                  child: ReorderableListView.builder(
                    buildDefaultDragHandles: false,
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: p.tracks.length,
                    onReorderItem: (a, b) => lib.reorderPlaylist(id, a, b),
                    header: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        children: [
                          const SizedBox(height: 8),
                          CoverArt(track: p.tracks.isEmpty ? null : p.tracks.first, size: 180, radius: 26, shadow: true),
                          const SizedBox(height: 20),
                          Text(p.name, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -0.5)),
                          const SizedBox(height: 4),
                          Text('${p.tracks.length} songs${p.imported ? ' · imported' : ''}', style: TextStyle(color: context.tokens.muted)),
                          const SizedBox(height: 16),
                          if (p.tracks.isNotEmpty)
                            Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
                              FilledButton.icon(onPressed: () => player.playQueue(p.tracks), icon: const Icon(Icons.play_arrow_rounded), label: const Text('Play')),
                              OutlinedButton.icon(onPressed: () => player.shufflePlay(p.tracks), icon: const Icon(Icons.shuffle_rounded), label: const Text('Shuffle')),
                            ])
                          else
                            const Padding(padding: EdgeInsets.only(top: 24), child: Text('Empty for now. Use ⋮ → "Add to playlist" on any song.', textAlign: TextAlign.center)),
                        ],
                      ),
                    ),
                    itemBuilder: (_, i) {
                      final t = p.tracks[i];
                      return KeyedSubtree(
                        key: ValueKey(t.id),
                        child: TrackTile(
                          track: t,
                          showHeart: false,
                          onPlay: () => player.playQueue(p.tracks, start: i),
                          onRemove: () => lib.removeFromPlaylist(id, t),
                          trailing: ReorderableDragStartListener(index: i, child: Padding(padding: const EdgeInsets.all(6), child: Icon(Icons.drag_handle_rounded, color: context.tokens.muted))),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const MiniPlayerBar(),
              SizedBox(height: MediaQuery.paddingOf(context).bottom),
            ],
          ),
        ),
      ),
    );
  }
}
