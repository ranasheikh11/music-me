import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../data/models/collection.dart';
import '../../data/models/track.dart';
import '../../data/providers/audio_provider.dart';
import '../../data/sample_catalog.dart';
import '../../state/library_controller.dart';
import '../../state/nav.dart';
import '../../state/player_controller.dart';
import '../../state/providers.dart';
import '../../state/taste.dart';
import '../../widgets/common.dart';
import '../../widgets/page_header.dart';
import '../../widgets/track_tile.dart';
import '../library/playlist_page.dart';
import 'collection_page.dart';

class SearchPage extends ConsumerStatefulWidget {
  const SearchPage({super.key});
  @override
  ConsumerState<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends ConsumerState<SearchPage> {
  final _ctrl = TextEditingController();
  Timer? _debounce;
  int _req = 0;
  String _q = '';
  List<Track> _local = [];
  List<Track> _remote = [];
  List<Collection> _collections = [];
  _Kind _kind = _Kind.all;
  _Length _length = _Length.any;
  bool _loading = false;
  String? _error;
  bool _spotify = false;
  ({String title, List<Track> tracks})? _import;
  static const _recentKey = 'recent_searches';

  List<String> get _recent => ref.read(prefsProvider).getStringList(_recentKey) ?? [];

  void _saveRecent(String q) {
    final l = [q, ..._recent.where((e) => e != q)].take(8).toList();
    ref.read(prefsProvider).setStringList(_recentKey, l);
    ref.read(searchLogProvider.notifier).add(q);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    setState(() {});
    _debounce = Timer(const Duration(milliseconds: 400), () => _run(v));
  }

  Future<void> _run(String raw) async {
    final q = raw.trim();
    final req = ++_req;
    if (q.isEmpty) {
      setState(() {
        _q = '';
        _local = [];
        _remote = [];
        _collections = [];
        _loading = false;
        _error = null;
        _spotify = false;
        _import = null;
      });
      return;
    }
    final lib = ref.read(libraryProvider);
    final low = q.toLowerCase();
    final pool = {for (final t in [...sampleCatalog, ...lib.liked, ...lib.history]) t.id: t}.values;
    final onlyCollections = _kind.collection != null;
    final local = onlyCollections ? <Track>[] : pool.where((t) => t.title.toLowerCase().contains(low) || t.artist.toLowerCase().contains(low)).toList();

    final isUrl = q.startsWith('http');
    final spotify = isUrl && q.contains('spotify.com');
    final remote = ref.read(remoteProvider);
    setState(() {
      _q = q;
      _local = isUrl ? [] : local;
      _remote = [];
      _collections = [];
      _import = null;
      _spotify = spotify;
      _error = null;
      _loading = remote.canSearch && (!spotify || remote.canImportSpotify);
    });
    if (!remote.canSearch || (spotify && !remote.canImportSpotify)) return;
    _saveRecent(q);

    try {
      if (spotify || (isUrl && YouTubeProvider.isPlaylistUrl(q))) {
        final r = await remote.importPlaylist(q, spotify: spotify);
        if (req != _req || !mounted) return;
        setState(() {
          _import = r;
          _loading = false;
        });
      } else if (_kind.collection != null) {
        final r = await remote.collections(q, _kind.collection!);
        if (req != _req || !mounted) return;
        setState(() {
          _collections = r;
          _loading = false;
        });
      } else {
        final r = await remote.search(q);
        if (req != _req || !mounted) return;
        setState(() {
          _remote = r;
          _loading = false;
        });
      }
    } catch (_) {
      if (req != _req || !mounted) return;
      setState(() {
        _loading = false;
        _error = "YouTube didn't answer just now. Check your connection and try again.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final player = ref.read(playerProvider.notifier);
    final muted = context.tokens.muted;
    final songsOnly = _kind == _Kind.songs;
    final all = [..._local, if (songsOnly) ..._remote.where(_looksLikeSong) else ..._remote].where(_length.allows).toList();

    return PageBody(
      child: Column(
        children: [
          const PageHeader(title: 'Search', subtitle: 'Songs, artists, or paste a playlist link'),
          const SizedBox(height: 8),
          TextField(
            controller: _ctrl,
            onChanged: _onChanged,
            onSubmitted: _run,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'What do you feel like hearing?',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _ctrl.text.isEmpty
                  ? null
                  : IconButton(icon: const Icon(Icons.close_rounded), onPressed: () { _ctrl.clear(); _run(''); }),
            ),
          ),
          const SizedBox(height: 12),
          _filterBar(),
          const SizedBox(height: 4),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (_q.isEmpty) ..._idle(context),
                if (_spotify && !ref.watch(remoteProvider).canImportSpotify) _infoCard(context, Icons.info_outline_rounded, 'Spotify import needs the resolver backend', 'Spotify only shares song details, not audio. Start the backend (see /backend) and add its address in Settings → Resolver backend. Meanwhile, YouTube playlist links work on desktop.'),
                if (_q.isNotEmpty && !ref.watch(remoteProvider).canSearch)
                  _infoCard(context, Icons.public_rounded, 'Web mode is demo-only', 'Browsers block YouTube audio. Run the desktop app, or add a resolver backend address in Settings.'),
                if (_import != null) _importCard(context, _import!),
                if (_loading) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
                if (_error != null) _infoCard(context, Icons.cloud_off_rounded, 'Hmm, that didn\'t work', _error!),
                if (_collections.isNotEmpty) ...[
                  SectionHeader(_kind.label, subtitle: _kind == _Kind.artists ? 'Tap an artist to see their songs' : 'Tap to open, play or save'),
                  for (final c in _collections) _CollectionTile(c: c, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CollectionPage(collection: c)))),
                ],
                if (all.isNotEmpty) ...[
                  SectionHeader('Results', subtitle: _remote.isEmpty ? 'From your library & demo songs' : 'Library, demo songs & YouTube'),
                  for (var i = 0; i < all.length; i++) TrackTile(track: all[i], onPlay: () => player.playQueue(all, start: i)),
                ],
                if (_q.isNotEmpty && !_loading && all.isEmpty && _collections.isEmpty && _import == null && !_spotify && _error == null && ref.watch(remoteProvider).canSearch)
                  EmptyState(icon: Icons.search_off_rounded, title: 'No matches for "$_q"', message: 'Try a different spelling, or just the artist name.'),
                if (_q.isNotEmpty && !_loading && all.isEmpty && !ref.watch(remoteProvider).canSearch && !_spotify)
                  EmptyState(icon: Icons.search_off_rounded, title: 'No demo songs match "$_q"', message: 'Try "SoundHelix".'),
                Center(child: Padding(padding: const EdgeInsets.only(top: 8), child: Text('Music Me only streams audio — no video is ever downloaded.', style: TextStyle(color: muted, fontSize: 12)))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _setKind(_Kind k) {
    if (k == _kind) return;
    setState(() => _kind = k);
    if (_ctrl.text.trim().isNotEmpty) _run(_ctrl.text);
  }

  Widget _filterBar() {
    final showLength = _kind == _Kind.all || _kind == _Kind.songs;
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final k in _Kind.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(showCheckmark: false, selected: _kind == k, avatar: Icon(k.icon, size: 17), label: Text(k.label), onSelected: (_) => _setKind(k)),
                ),
            ]),
          ),
        ),
        if (showLength)
          PopupMenuButton<_Length>(
            tooltip: 'Length',
            initialValue: _length,
            onSelected: (v) => setState(() => _length = v),
            itemBuilder: (_) => [for (final l in _Length.values) CheckedPopupMenuItem(value: l, checked: _length == l, child: Text(l.label))],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.timer_outlined, size: 18, color: _length == _Length.any ? context.tokens.muted : Theme.of(context).colorScheme.primary),
                const SizedBox(width: 4),
                Text(_length == _Length.any ? 'Length' : _length.label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _length == _Length.any ? context.tokens.muted : Theme.of(context).colorScheme.primary)),
              ]),
            ),
          ),
      ],
    );
  }

  List<Widget> _idle(BuildContext context) {
    final recent = _recent;
    return [
      if (recent.isNotEmpty) ...[
        SectionHeader('Recent searches', trailing: TextButton(onPressed: () { ref.read(prefsProvider).remove(_recentKey); ref.read(searchLogProvider.notifier).clear(); setState(() {}); }, child: const Text('Clear'))),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final r in recent) ActionChip(avatar: const Icon(Icons.history_rounded, size: 16), label: Text(r), onPressed: () { _ctrl.text = r; _run(r); })]),
      ],
      const SectionHeader('Try asking for'),
      Wrap(spacing: 8, runSpacing: 8, children: [for (final r in ['lofi beats', 'rainy day acoustic', 'SoundHelix', 'focus music']) ActionChip(label: Text(r), onPressed: () { _ctrl.text = r; _run(r); })]),
    ];
  }

  Widget _infoCard(BuildContext context, IconData icon, String title, String msg) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: GlassCard(
          padding: const EdgeInsets.all(18),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 14),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text(msg, style: TextStyle(color: context.tokens.muted, height: 1.4))])),
          ]),
        ),
      );

  Widget _importCard(BuildContext context, ({String title, List<Track> tracks}) r) {
    final lib = ref.read(libraryProvider.notifier);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: GlassCard(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.playlist_add_check_circle_rounded, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
          ]),
          const SizedBox(height: 4),
          Text('${r.tracks.length} songs found', style: TextStyle(color: context.tokens.muted)),
          const SizedBox(height: 14),
          Wrap(spacing: 10, runSpacing: 10, children: [
            FilledButton.icon(
              onPressed: () {
                final id = lib.createPlaylist(r.title, tracks: r.tracks, imported: true);
                toast(context, 'Imported "${r.title}" to your library');
                ref.read(navProvider.notifier).go(2);
                Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PlaylistPage(id: id)));
              },
              icon: const Icon(Icons.download_done_rounded),
              label: const Text('Save to library'),
            ),
            OutlinedButton.icon(onPressed: () => ref.read(playerProvider.notifier).playQueue(r.tracks), icon: const Icon(Icons.play_arrow_rounded), label: const Text('Just play it')),
          ]),
        ]),
      ),
    );
  }
}

enum _Kind {
  all('All', Icons.apps_rounded),
  songs('Songs', Icons.music_note_rounded),
  albums('Albums', Icons.album_rounded),
  playlists('Playlists', Icons.queue_music_rounded),
  artists('Artists', Icons.person_rounded);

  const _Kind(this.label, this.icon);
  final String label;
  final IconData icon;

  CollectionKind? get collection => switch (this) {
        albums => CollectionKind.album,
        playlists => CollectionKind.playlist,
        artists => CollectionKind.artist,
        _ => null,
      };
}

enum _Length {
  any('Any length'),
  short('Under 3 min'),
  medium('3 \u2013 6 min'),
  long('Over 6 min');

  const _Length(this.label);
  final String label;

  bool allows(Track t) {
    if (this == any || t.durationMs == 0) return true;
    final m = t.durationMs / 60000;
    return switch (this) { short => m < 3, medium => m >= 3 && m <= 6, long => m > 6, any => true };
  }
}

bool _looksLikeSong(Track t) {
  if (t.durationMs > 0 && (t.durationMs < 60000 || t.durationMs > 600000)) return false;
  final low = t.title.toLowerCase();
  return !(low.contains('full album') || low.contains('jukebox') || low.contains('nonstop') || low.contains('non stop') || RegExp(r'\b\d+\s*(hour|hr)s?\b').hasMatch(low));
}

class _CollectionTile extends ConsumerStatefulWidget {
  const _CollectionTile({required this.c, required this.onTap});
  final Collection c;
  final VoidCallback onTap;

  @override
  ConsumerState<_CollectionTile> createState() => _CollectionTileState();
}

class _CollectionTileState extends ConsumerState<_CollectionTile> {
  bool _busy = false;

  Future<void> _playNow() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final tracks = await ref.read(collectionTracksProvider(widget.c).future);
      if (!mounted) return;
      if (tracks.isEmpty) {
        toast(context, 'No songs found in "${widget.c.title}"');
      } else {
        ref.read(playerProvider.notifier).playQueue(tracks);
      }
    } catch (_) {
      if (mounted) toast(context, "Couldn't load that one. Try again.");
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final cs = Theme.of(context).colorScheme;
    final artist = c.kind == CollectionKind.artist;
    final icon = artist ? Icons.person_rounded : Icons.album_rounded;
    return InkWell(
      borderRadius: BorderRadius.circular(AppTokens.radiusM),
      hoverColor: cs.primary.withValues(alpha: 0.06),
      onTap: widget.onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(color: cs.primaryContainer, borderRadius: BorderRadius.circular(artist ? 28 : 10)),
              clipBehavior: Clip.antiAlias,
              child: c.coverUrl == null ? Icon(icon, color: cs.primary) : Image.network(c.coverUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => Icon(icon, color: cs.primary)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(artist ? cleanArtist(c.title) : c.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text([c.subtitle, if (c.count > 0) '${c.count} songs'].where((e) => e.isNotEmpty).join(' \u00b7 '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: context.tokens.muted, fontSize: 13)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Play',
              child: InkResponse(
                onTap: _playNow,
                radius: 24,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primary),
                  child: _busy
                      ? Padding(padding: const EdgeInsets.all(11), child: CircularProgressIndicator(strokeWidth: 2.4, color: cs.onPrimary))
                      : Icon(Icons.play_arrow_rounded, color: cs.onPrimary, size: 24),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: context.tokens.muted),
          ],
        ),
      ),
    );
  }
}
