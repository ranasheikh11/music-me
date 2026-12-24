import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/models/track.dart';
import '../state/player_controller.dart';
import 'ytdlp.dart';

/// Only runs in builds made with --dart-define=MUSIC_ME_SELFTEST=true.
/// Proves the whole local path (yt-dlp -> URL -> real player) on this machine, muted.
final selftestProvider = Provider<void>((ref) {
  if (!const bool.fromEnvironment('MUSIC_ME_SELFTEST')) return;
  unawaited(() async {
    try {
      await YtDlp.instance.ensure();
      final sw = Stopwatch()..start();
      final u = await YtDlp.instance.audioUrl('CWG-GDfejmY');
      final r = await http.get(u, headers: {'Range': 'bytes=0-65535'});
      debugPrint('[selftest] resolve ${sw.elapsedMilliseconds}ms, range -> ${r.statusCode} ${r.bodyBytes.length}B');
      final pl = await YtDlp.instance.playlist('https://www.youtube.com/playlist?list=PLzxTmXYDR-xVo6NrsmMZCsz7Lqf2QVmhP');
      debugPrint('[selftest] playlist "${pl.title}" ${pl.tracks.length} tracks');

      final p = ref.read(playerProvider.notifier);
      p.setVolume(0);
      final t0 = Stopwatch()..start();
      await p.playQueue([const Track(id: 'yt_CWG-GDfejmY', title: 'selftest', artist: 'x', youtubeId: 'CWG-GDfejmY', durationMs: 261000)]);
      for (var i = 0; i < 6; i++) {
        await Future<void>.delayed(const Duration(seconds: 2));
        final s = ref.read(playerProvider);
        debugPrint('[selftest] t=${t0.elapsedMilliseconds}ms playing=${s.playing} loading=${s.loading} pos=${ref.read(positionProvider).value?.inMilliseconds}ms err=${s.error}');
      }
      debugPrint('[selftest] seek to 120s');
      final t1 = Stopwatch()..start();
      await p.seek(const Duration(seconds: 120));
      for (var i = 0; i < 3; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        debugPrint('[selftest] after seek +${t1.elapsedMilliseconds}ms pos=${ref.read(positionProvider).value?.inMilliseconds}ms loading=${ref.read(playerProvider).loading}');
      }
      await p.stop();
      p.setVolume(1);
      debugPrint('[selftest] done');
    } catch (e) {
      debugPrint('[selftest] FAILED: $e');
    }
  }());
});
