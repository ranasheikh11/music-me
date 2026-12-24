import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/track.dart';
import 'providers.dart';

const _ttl = Duration(hours: 6);

class HomeCategory {
  const HomeCategory(this.id, this.title, this.subtitle, this.query);
  final String id;
  final String title;
  final String subtitle;
  final String query;

  @override
  bool operator ==(Object other) => other is HomeCategory && other.id == id && other.query == query && other.title == title;

  @override
  int get hashCode => Object.hash(id, query, title);
}

/// Home shelves. Each one is a search against the backend, cached 6h.
List<HomeCategory> homeCategories() {
  final now = DateTime.now();
  const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  final year = now.year - 10;
  return [
    const HomeCategory('trending', 'Trending now', 'What everyone is playing', 'new songs official audio'),
    const HomeCategory('popular', 'Popular hits', 'All-time favourites', 'most popular songs of all time official audio'),
    HomeCategory('throwback', 'On this day', '${months[now.month - 1]} ${now.day}, \u2018${year % 100} throwbacks', 'top hits $year official audio'),
    const HomeCategory('bangla', 'Bangla hits', 'Songs from home', 'bangla new song official audio'),
    const HomeCategory('chill', 'Chill vibes', 'Slow down and breathe', 'chill lofi relaxing songs'),
    const HomeCategory('workout', 'Workout energy', 'Pump it up', 'workout gym motivation songs'),
  ];
}

final categoryProvider = FutureProvider.family<List<Track>, HomeCategory>((ref, cat) async {
  final prefs = ref.read(prefsProvider);
  final key = 'home_${cat.id}_v1_${cat.query.hashCode}';
  final raw = prefs.getString(key);
  if (raw != null) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final age = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(j['at'] as int));
      final tracks = (j['tracks'] as List).map((e) => Track.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      if (age < _ttl && tracks.isNotEmpty) return tracks;
    } catch (_) {}
  }
  final remote = ref.read(remoteProvider);
  if (!remote.canSearch) return const [];
  final found = await remote.search(cat.query);
  final tracks = found.where((t) => t.durationMs >= 90000 && t.durationMs <= 600000).take(16).toList();
  if (tracks.isNotEmpty) {
    prefs.setString(key, jsonEncode({'at': DateTime.now().millisecondsSinceEpoch, 'tracks': tracks.map((t) => t.toJson()).toList()}));
  }
  return tracks;
});

/// Kept for the hero / other callers.
final trendingProvider = FutureProvider<List<Track>>((ref) => ref.watch(categoryProvider(homeCategories().first).future));

/// Pull-to-refresh for Home: drop cached shelves and fetch them again.
void refreshHome(WidgetRef ref) {
  final prefs = ref.read(prefsProvider);
  for (final k in prefs.getKeys().where((k) => k.startsWith('home_')).toList()) {
    prefs.remove(k);
  }
  ref.invalidate(categoryProvider);
}
