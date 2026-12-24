import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/utils/format.dart';
import '../data/models/track.dart';
import 'library_controller.dart';
import 'providers.dart';
import 'trending.dart';

/// Everything the user has searched for, newest first. Feeds recommendations.
class SearchLog extends Notifier<List<String>> {
  static const _key = 'search_log_v1';

  @override
  List<String> build() {
    final p = ref.read(prefsProvider);
    // first run after this feature shipped: seed from the older recent-searches list
    return p.getStringList(_key) ?? p.getStringList('recent_searches') ?? const [];
  }

  void add(String q) {
    final t = q.trim();
    if (t.length < 2 || t.startsWith('http') || t.contains('spotify.com') || t.contains('youtu')) return;
    final l = [t, ...state.where((e) => e.toLowerCase() != t.toLowerCase())].take(20).toList();
    state = l;
    ref.read(prefsProvider).setStringList(_key, l);
  }

  void clear() {
    state = const [];
    ref.read(prefsProvider).remove(_key);
  }
}

final searchLogProvider = NotifierProvider<SearchLog, List<String>>(SearchLog.new);

bool _isReal(Track t) => !(t.youtubeId == null && t.streamUrl != null); // skip bundled demo songs

/// Ids the user has already played or liked; we don't suggest these again.
Set<String> heardIds(LibraryState lib) => {for (final t in lib.history) t.id, for (final t in lib.liked) t.id};

/// Shelves derived from what the user searches and plays.
/// Equal inputs give equal (cacheable) categories, so nothing refetches needlessly.
final tasteCategoriesProvider = Provider<List<HomeCategory>>((ref) {
  final searches = ref.watch(searchLogProvider);
  final lib = ref.watch(libraryProvider);
  final out = <HomeCategory>[];

  // 1) latest distinct searches
  for (final q in searches.take(2)) {
    final query = q.trim().split(RegExp(r'\s+')).length < 3 ? '$q songs' : q;
    out.add(HomeCategory('sug_q_${q.toLowerCase()}', 'Because you searched "$q"', 'Based on your recent searches', query));
  }

  // 2) artists you keep coming back to (recent plays weigh more, likes weigh most)
  final score = <String, double>{};
  final names = <String, String>{};
  void bump(Track t, double w) {
    if (!_isReal(t)) return;
    final a = cleanArtist(t.artist);
    if (a.isEmpty || a.toLowerCase() == 'unknown') return;
    final k = a.toLowerCase();
    score[k] = (score[k] ?? 0) + w;
    names[k] = a;
  }

  for (var i = 0; i < lib.history.length; i++) {
    bump(lib.history[i], 2.0 * (1 - i / 60));
  }
  for (final t in lib.liked) {
    bump(t, 3);
  }
  for (final p in lib.playlists) {
    for (final t in p.tracks) {
      bump(t, 1);
    }
  }
  final top = score.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  for (final e in top.take(2)) {
    final n = names[e.key]!;
    out.add(HomeCategory('sug_a_${e.key}', 'More like $n', 'Because you keep listening to them', '$n popular songs'));
  }
  return out;
});

/// One blended mix: round-robin across taste shelves, minus what you've heard.
final madeForYouProvider = FutureProvider<List<Track>>((ref) async {
  final cats = ref.watch(tasteCategoriesProvider);
  if (cats.isEmpty) return const [];
  final lists = <List<Track>>[];
  for (final c in cats) {
    try {
      lists.add(await ref.watch(categoryProvider(c).future));
    } catch (_) {}
  }
  final heard = heardIds(ref.read(libraryProvider));
  final seen = <String>{};
  final mix = <Track>[];
  for (var i = 0; mix.length < 20; i++) {
    var any = false;
    for (final l in lists) {
      if (i < l.length) {
        any = true;
        final t = l[i];
        if (!heard.contains(t.id) && seen.add(t.id)) mix.add(t);
      }
    }
    if (!any) break;
  }
  return mix;
});
