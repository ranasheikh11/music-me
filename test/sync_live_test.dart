// Runs the sync scenarios against a REAL backend over HTTP.
// SYNC_URL=http://127.0.0.1:8790 flutter test test/sync_live_test.dart
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:music_me/data/models/track.dart';
import 'package:music_me/state/library_controller.dart';
import 'package:music_me/state/providers.dart';
import 'package:music_me/state/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

final url = Platform.environment['SYNC_URL'] ?? '';
Track t(String id) => Track(id: 'yt_$id', title: 'Song $id', artist: 'Artist', youtubeId: id);

Future<ProviderContainer> device() async {
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues({'backend_url': url});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  c.read(syncProvider);
  return c;
}

Set<String> liked(ProviderContainer c) => c.read(libraryProvider).liked.map((e) => e.id).toSet();

void main() {
  String newCode() => SyncController.newCode();

  test('real server: device B gets what device A saved; later changes merge', () async {
    await http.runWithClient(() async {
      final code = newCode();
      final a = await device();
      a.read(libraryProvider.notifier).toggleLike(t('x'));
      await a.read(syncProvider.notifier).enable(code);

      final b = await device();
      await b.read(syncProvider.notifier).enable(code);
      expect(liked(b), {'yt_x'});

      // both change while "offline" from each other, then sync
      a.read(libraryProvider.notifier).toggleLike(t('p'));
      b.read(libraryProvider.notifier).toggleLike(t('q'));
      await a.read(syncProvider.notifier).syncNow();
      await b.read(syncProvider.notifier).syncNow();
      await a.read(syncProvider.notifier).syncNow();
      expect(liked(a), {'yt_x', 'yt_p', 'yt_q'});
      expect(liked(b), {'yt_x', 'yt_p', 'yt_q'});

      // a different code sees nothing
      final other = await device();
      await other.read(syncProvider.notifier).enable(newCode());
      expect(liked(other), isEmpty);
    }, () => http.Client());
  }, skip: url.isEmpty ? 'set SYNC_URL' : false);
}
