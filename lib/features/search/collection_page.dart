import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/models/collection.dart';
import '../../data/models/track.dart';
import '../../state/library_controller.dart';
import '../../state/nav.dart';
import '../../state/player_controller.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/page_header.dart';
import '../../widgets/sky_background.dart';
import '../../widgets/track_tile.dart';
import '../library/playlist_page.dart';
import '../mini_player/mini_player_bar.dart';

bool _songLike(Track t) => t.durationMs == 0 || (t.durationMs >= 60000 && t.durationMs <= 600000);

final collectionTracksProvider = FutureProvider.family<List<Track>, Collection>((ref, c) async {
  final remote = ref.read(remoteProvider);
  if (c.kind == CollectionKind.artist) {
    final found = await remote.search('${c.title} songs');
    return found.where(_songLike).toList();
  }
  return (await remote.importPlaylist(c.playlistUrl)).tracks;
});

/// An album, public playlist or artist: cover, play / shuffle / save, then the songs.
class CollectionPage extends ConsumerWidget {
  const CollectionPage({super.key, required this.collection});
  final Collection collection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = collection;
    final async = ref.watch(collectionTracksProvider(c));
    final player = ref.read(playerProvider.notifier);
    final cs = Theme.of(context).colorScheme;
    final artist = c.kind == CollectionKind.artist;
    final tracks = async.value ?? const <Track>[];

    return Scaffold(
      body: SkyBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(padding: const EdgeInsets.fromLTRB(4, 4, 4, 0), child: Row(children: const [BackButton()])),
              Expanded(
                child: PageBody(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 24),
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          _Cover(url: c.coverUrl, round: artist, size: 132),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(artist ? 'ARTIST' : (c.kind == CollectionKind.album ? 'ALBUM' : 'PLAYLIST'), style: TextStyle(fontSize: 11.5, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: context.tokens.muted)),
                                const SizedBox(height: 6),
                                Text(c.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.8, height: 1.1)),
                                const SizedBox(height: 6),
                                Text(
                                  [if (!artist && c.subtitle.isNotEmpty && c.subtitle != 'Playlist') c.subtitle, if (tracks.isNotEmpty) '${tracks.length} songs'].join(' \u00b7 '),
                                  style: TextStyle(color: context.tokens.muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.icon(onPressed: tracks.isEmpty ? null : () => player.playQueue(tracks), icon: const Icon(Icons.play_arrow_rounded), label: const Text('Play')),
                          OutlinedButton.icon(onPressed: tracks.isEmpty ? null : () => player.shufflePlay(tracks), icon: const Icon(Icons.shuffle_rounded), label: const Text('Shuffle')),
                          if (!artist)
                            OutlinedButton.icon(
                              onPressed: tracks.isEmpty
                                  ? null
                                  : () {
                                      final id = ref.read(libraryProvider.notifier).createPlaylist(c.title, tracks: tracks, imported: true);
                                      toast(context, 'Saved "${c.title}" to your library');
                                      ref.read(navProvider.notifier).go(2);
                                      Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => PlaylistPage(id: id)));
                                    },
                              icon: const Icon(Icons.library_add_rounded),
                              label: const Text('Save to library'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (async.isLoading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator())),
                      if (async.hasError)
                        GlassCard(
                          padding: const EdgeInsets.all(16),
                          child: Row(children: [
                            Icon(Icons.cloud_off_rounded, color: cs.primary),
                            const SizedBox(width: 12),
                            const Expanded(child: Text("Couldn't open this one. Check your connection and try again.")),
                            TextButton(onPressed: () => ref.invalidate(collectionTracksProvider(c)), child: const Text('Retry')),
                          ]),
                        ),
                      if (!async.isLoading && !async.hasError && tracks.isEmpty)
                        const Padding(padding: EdgeInsets.symmetric(vertical: 32), child: EmptyState(icon: Icons.music_off_rounded, title: 'No songs here', message: 'This one came back empty. Try another result.')),
                      for (var i = 0; i < tracks.length; i++) TrackTile(track: tracks[i], onPlay: () => player.playQueue(tracks, start: i)),
                    ],
                  ),
                ),
              ),
              const MiniPlayerBar(),
            ],
          ),
        ),
      ),
    );
  }
}

class _Cover extends StatelessWidget {
  const _Cover({required this.url, required this.round, required this.size});
  final String? url;
  final bool round;
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final r = BorderRadius.circular(round ? size : AppTokens.radiusM);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(borderRadius: r, color: cs.primaryContainer, boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 24, offset: const Offset(0, 10))]),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? Icon(round ? Icons.person_rounded : Icons.album_rounded, size: size * 0.4, color: cs.primary)
          : Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, _, _) => Icon(round ? Icons.person_rounded : Icons.album_rounded, size: size * 0.4, color: cs.primary)),
    );
  }
}
