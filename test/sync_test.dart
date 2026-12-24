import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_me/data/models/track.dart';
import 'package:music_me/state/library_controller.dart';
import 'package:music_me/state/providers.dart';
import 'package:music_me/state/sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// In-memory stand-in for the backend's /sync, following the same rules
/// (a save whose base doesn't match what the server has gets a 409).
class FakeServer {
  final Map<String, ({int at, Map<String, dynamic> data})> rows = {};
  int clock = 1000;

  Future<http.Response> handle(http.Request r) async {
    final code = r.headers['X-Sync-Code'] ?? r.headers['x-sync-code'] ?? '';
    if (code.length < 16) return http.Response('{"detail":"short"}', 400);
    final row = rows[code];
    if (r.method == 'GET') {
      return http.Response(jsonEncode({'updatedAt': row?.at ?? 0, 'data': row?.data}), 200);
    }
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    final current = row?.at ?? 0;
    if (body['baseUpdatedAt'] != current) {
      return http.Response(jsonEncode({'conflict': true, 'updatedAt': current, 'data': row?.data}), 409);
    }
    rows[code] = (at: ++clock, data: Map<String, dynamic>.from(body['data'] as Map));
    return http.Response(jsonEncode({'updatedAt': clock}), 200);
  }
}

const code = 'abcdefghjkmnpqrstuvwxyz2';
Track t(String id) => Track(id: 'yt_$id', title: 'Song $id', artist: 'Artist', youtubeId: id);

Future<ProviderContainer> device() async {
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues({'backend_url': 'https://server.example'});
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(overrides: [prefsProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  c.read(syncProvider); // starts the controller (hooks the library)
  return c;
}

void main() {
  test('a new device receives the library saved by another one', () async {
    final server = FakeServer();
    await http.runWithClient(() async {
      final a = await device();
      a.read(libraryProvider.notifier).toggleLike(t('x'));
      await a.read(syncProvider.notifier).enable(code);
      expect(server.rows[code]!.data['liked'], hasLength(1));

      final b = await device();
      expect(b.read(libraryProvider).liked, isEmpty);
      await b.read(syncProvider.notifier).enable(code);
      expect(b.read(libraryProvider).liked.map((e) => e.id), ['yt_x']);
      expect(b.read(syncProvider).status, 'Up to date');
    }, () => MockClient(server.handle));
  });

  test('a change on one device shows up on the other', () async {
    final server = FakeServer();
    await http.runWithClient(() async {
      final a = await device();
      await a.read(syncProvider.notifier).enable(code);
      final b = await device();
      await b.read(syncProvider.notifier).enable(code);

      a.read(libraryProvider.notifier).toggleLike(t('y'));
      await a.read(syncProvider.notifier).syncNow();
      await b.read(syncProvider.notifier).syncNow();
      expect(b.read(libraryProvider).liked.map((e) => e.id), ['yt_y']);
    }, () => MockClient(server.handle));
  });

  test('changes made on both devices at once are merged, nothing is lost', () async {
    final server = FakeServer();
    await http.runWithClient(() async {
      final a = await device();
      await a.read(syncProvider.notifier).enable(code);
      final b = await device();
      await b.read(syncProvider.notifier).enable(code);

      a.read(libraryProvider.notifier).toggleLike(t('p')); // both offline, both like something
      b.read(libraryProvider.notifier).toggleLike(t('q'));
      await a.read(syncProvider.notifier).syncNow();
      await b.read(syncProvider.notifier).syncNow(); // server moved on: merge, then save
      await a.read(syncProvider.notifier).syncNow();

      Set<String> ids(ProviderContainer c) => c.read(libraryProvider).liked.map((e) => e.id).toSet();
      expect(ids(a), {'yt_p', 'yt_q'});
      expect(ids(b), {'yt_p', 'yt_q'});
    }, () => MockClient(server.handle));
  });

  test('an unreachable server never loses local data', () async {
    await http.runWithClient(() async {
      final a = await device();
      a.read(libraryProvider.notifier).toggleLike(t('z'));
      await a.read(syncProvider.notifier).enable(code);
      expect(a.read(libraryProvider).liked, hasLength(1));
      expect(a.read(syncProvider).status, contains("Couldn't reach"));
    }, () => MockClient((r) async => throw http.ClientException('offline')));
  });

  test('turning sync off forgets the code but keeps the library', () async {
    final server = FakeServer();
    await http.runWithClient(() async {
      final a = await device();
      a.read(libraryProvider.notifier).toggleLike(t('k'));
      await a.read(syncProvider.notifier).enable(code);
      await a.read(syncProvider.notifier).disable();
      expect(a.read(syncProvider).on, isFalse);
      expect(a.read(libraryProvider).liked, hasLength(1));
    }, () => MockClient(server.handle));
  });
}
