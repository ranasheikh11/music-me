import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:music_me/data/models/track.dart';
import 'package:music_me/data/providers/backend_provider.dart';

void main() {
  group('access key in the backend URL', () {
    test('is split off and sent with every request', () {
      final b = BackendProvider('https://music.example.com/?key=s3cret');
      expect(b.base, 'https://music.example.com');
      expect(b.key, 's3cret');
    });

    test('plain URLs are untouched', () {
      final b = BackendProvider('http://localhost:8787/');
      expect(b.base, 'http://localhost:8787');
      expect(b.key, isNull);
    });
  });

  group('audio cooldown', () {
    const track = Track(id: 'yt_abc', title: 'Song', artist: 'Artist', youtubeId: 'abc');

    test('success returns a stream URL carrying the key', () async {
      await http.runWithClient(() async {
        final b = BackendProvider('https://h.example?key=k1');
        final uri = await b.resolve(track);
        expect(uri.toString(), 'https://h.example/stream/abc?key=k1');
      }, () => MockClient((r) async => http.Response('{"ok":true}', 200)));
    });

    test('after one failure it skips the backend instead of retrying every track', () async {
      var calls = 0;
      await http.runWithClient(() async {
        final b = BackendProvider('https://h.example');
        expect(await b.resolve(track), isNull); // 502 (e.g. YouTube bot check)
        expect(await b.resolve(track), isNull); // cooling down: no network call
        expect(calls, 1);
      }, () => MockClient((r) async {
            calls++;
            return http.Response('{"detail":"Sign in to confirm you are not a bot"}', 502);
          }));
    });
  });
}
