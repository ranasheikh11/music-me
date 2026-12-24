import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/playlist.dart';

import 'package:flutter/foundation.dart' show kIsWeb;

import '../../services/files.dart';
import '../../state/library_controller.dart';
import '../../state/nav.dart';
import '../../state/player_controller.dart';
import '../../widgets/common.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/page_header.dart';
import '../../widgets/track_tile.dart';
import 'playlist_page.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});
  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final lib = ref.watch(libraryProvider);
    final player = ref.read(playerProvider.notifier);

    return PageBody(
      child: Column(
        children: [
          const PageHeader(
            title: 'Library',
            subtitle: 'Everything you love, in one place',
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final t in [
                        (0, 'Playlists', Icons.queue_music_rounded),
                        (1, 'Liked', Icons.favorite_rounded),
                        (2, 'Recent', Icons.history_rounded),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            showCheckmark: false,
                            selected: _tab == t.$1,
                            avatar: Icon(t.$3, size: 18),
                            label: Text(
                              t.$2 == 'Liked' && lib.liked.isNotEmpty
                                  ? 'Liked \u00b7 ${lib.liked.length}'
                                  : t.$2,
                            ),
                            onSelected: (_) => setState(() => _tab = t.$1),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (_tab == 0 && !kIsWeb && lib.playlists.isNotEmpty)
                IconButton(
                  tooltip: 'Add local files',
                  onPressed: _addLocal,
                  icon: const Icon(Icons.folder_open_rounded),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: switch (_tab) {
              0 => _playlists(context, lib.playlists),
              1 =>
                lib.liked.isEmpty
                    ? const EmptyState(
                        icon: Icons.favorite_border_rounded,
                        title: 'No favourites yet',
                        message: 'Tap the heart on any song and it will wait for you here.',
                      )
                    : ListView(
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(
                              children: [
                                FilledButton.icon(
                                  onPressed: () => player.playQueue(lib.liked),
                                  icon: const Icon(Icons.play_arrow_rounded),
                                  label: const Text('Play all'),
                                ),
                                const SizedBox(width: 10),
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      player.shufflePlay(lib.liked),
                                  icon: const Icon(Icons.shuffle_rounded),
                                  label: const Text('Shuffle'),
                                ),
                              ],
                            ),
                          ),
                          for (var i = 0; i < lib.liked.length; i++)
                            TrackTile(
                              track: lib.liked[i],
                              onPlay: () =>
                                  player.playQueue(lib.liked, start: i),
                            ),
                        ],
                      ),
              _ =>
                lib.history.isEmpty
                    ? const EmptyState(
                        icon: Icons.history_rounded,
                        title: 'Nothing played yet',
                        message: 'Your listening history will show up here.',
                      )
                    : ListView(
                        padding: const EdgeInsets.only(bottom: 24),
                        children: [
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton.icon(
                              onPressed: ref
                                  .read(libraryProvider.notifier)
                                  .clearHistory,
                              icon: const Icon(Icons.delete_sweep_rounded),
                              label: const Text('Clear history'),
                            ),
                          ),
                          for (var i = 0; i < lib.history.length; i++)
                            TrackTile(
                              track: lib.history[i],
                              onPlay: () =>
                                  player.playQueue(lib.history, start: i),
                            ),
                        ],
                      ),
            },
          ),
        ],
      ),
    );
  }

  Future<void> _addLocal() async {
    final tracks = await pickLocalTracks();
    if (tracks.isEmpty || !mounted) return;
    final id = ref.read(libraryProvider.notifier).addLocalTracks(tracks);
    toast(
      context,
      'Added ${tracks.length} song${tracks.length == 1 ? '' : 's'} from your device',
    );
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => PlaylistPage(id: id)));
  }

  Widget _playlists(BuildContext context, List<Playlist> lists) {
    Future<void> create() async {
      final name = await askName(context);
      if (name == null) return;
      final id = ref.read(libraryProvider.notifier).createPlaylist(name);
      if (!context.mounted) return;
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => PlaylistPage(id: id)));
    }

    final addLocal = _addLocal;

    if (lists.isEmpty) {
      return EmptyState(
        icon: Icons.queue_music_rounded,
        title: 'Start your first playlist',
        message: 'Make one from scratch, or paste a YouTube playlist link in Search.',
        action: Wrap(
          spacing: 10,
          runSpacing: 10,
          alignment: WrapAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: create,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New playlist'),
            ),
            if (!kIsWeb)
              OutlinedButton.icon(
                onPressed: addLocal,
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('Add local files'),
              ),
            OutlinedButton(
              onPressed: () => ref.read(navProvider.notifier).go(1),
              child: const Text('Go to Search'),
            ),
          ],
        ),
      );
    }
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, c) {
              final cols = (c.maxWidth / 178).floor().clamp(2, 6);
              return GridView.builder(
                padding: const EdgeInsets.only(top: 14, bottom: 24),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  mainAxisSpacing: 20,
                  crossAxisSpacing: 16,
                  mainAxisExtent: (c.maxWidth - 16 * (cols - 1)) / cols + 66,
                ),
                itemCount: lists.length + 1,
                itemBuilder: (_, i) {
                  final cs = Theme.of(context).colorScheme;
                  if (i == 0) {
                    return InkWell(
                      borderRadius: BorderRadius.circular(AppTokens.radiusM),
                      onTap: create,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AspectRatio(
                            aspectRatio: 1,
                            child: Container(
                              decoration: BoxDecoration(
                                color: cs.primaryContainer.withValues(
                                  alpha: 0.5,
                                ),
                                borderRadius: BorderRadius.circular(
                                  AppTokens.radiusM,
                                ),
                                border: Border.all(
                                  color: cs.primary.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Icon(
                                Icons.add_rounded,
                                size: 44,
                                color: cs.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'New playlist',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            'Start from scratch',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: context.tokens.muted,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  final p = lists[i - 1];
                  final n = p.tracks.length;
                  return InkWell(
                    borderRadius: BorderRadius.circular(AppTokens.radiusM),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PlaylistPage(id: p.id),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AspectRatio(
                          aspectRatio: 1,
                          child: CoverArt(
                            track: p.tracks.isEmpty ? null : p.tracks.first,
                            radius: AppTokens.radiusM,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '$n ${n == 1 ? 'song' : 'songs'}${p.imported ? ' \u00b7 imported' : ''}',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: context.tokens.muted,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}
