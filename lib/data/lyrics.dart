import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import 'models/track.dart';

class LyricLine {
  const LyricLine(this.time, this.text);
  final Duration time;
  final String text;
}

class Lyrics {
  const Lyrics({this.synced = const [], this.plain});
  final List<LyricLine> synced;
  final String? plain;
  bool get isEmpty => synced.isEmpty && (plain == null || plain!.trim().isEmpty);
}

final _lrc = RegExp(r'^\[(\d+):(\d+(?:\.\d+)?)\](.*)$');

List<LyricLine> parseLrc(String src) {
  final out = <LyricLine>[];
  for (final raw in src.split('\n')) {
    final m = _lrc.firstMatch(raw.trim());
    if (m == null) continue;
    final ms = ((int.parse(m[1]!) * 60 + double.parse(m[2]!)) * 1000).round();
    out.add(LyricLine(Duration(milliseconds: ms), m[3]!.trim()));
  }
  return out;
}

String _clean(String s) => s
    .replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), '')
    .replaceAll(RegExp(r'official|video|audio|lyrics|hd|hq', caseSensitive: false), '')
    .replaceAll(RegExp(r'\s+-\s+topic$', caseSensitive: false), '')
    .trim();

/// Free synced lyrics from LRCLIB (no key needed).
Future<Lyrics> fetchLyrics(Track t) async {
  var title = _clean(t.title);
  var artist = _clean(t.artist);
  // "Artist - Song" style YouTube titles
  if (title.contains(' - ')) {
    final parts = title.split(' - ');
    artist = parts.first.trim();
    title = parts.sublist(1).join(' - ').trim();
  }
  final uri = Uri.https('lrclib.net', '/api/search', {'track_name': title, 'artist_name': artist});
  final res = await http.get(uri).timeout(const Duration(seconds: 10));
  if (res.statusCode != 200) return const Lyrics();
  final list = (jsonDecode(res.body) as List).cast<Map<String, dynamic>>();
  if (list.isEmpty) return const Lyrics();
  list.sort((a, b) {
    int d(Map<String, dynamic> m) =>
        t.durationMs == 0 ? 0 : (((m['duration'] as num?) ?? 0) * 1000 - t.durationMs).abs().round();
    return d(a).compareTo(d(b));
  });
  final best = list.firstWhere((m) => (m['syncedLyrics'] as String?)?.isNotEmpty ?? false, orElse: () => list.first);
  final synced = best['syncedLyrics'] as String?;
  return Lyrics(synced: synced == null ? const [] : parseLrc(synced), plain: best['plainLyrics'] as String?);
}

final lyricsProvider = FutureProvider.family<Lyrics, Track>((ref, t) async {
  try {
    return await fetchLyrics(t);
  } catch (_) {
    return const Lyrics();
  }
});
