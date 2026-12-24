import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/collection.dart';
import '../models/track.dart';
import 'audio_provider.dart';

/// Talks to the optional self-hostable resolver in /backend.
class BackendProvider implements AudioProvider {
  BackendProvider(String url) : base = url.trim().replaceAll(RegExp(r'/+$'), '');
  final String base;

  @override
  String get name => 'Backend';

  Uri _u(String path, [Map<String, String>? q]) => Uri.parse('$base$path').replace(queryParameters: q);

  Future<dynamic> _get(String path, [Map<String, String>? q]) async {
    final r = await http.get(_u(path, q)).timeout(const Duration(seconds: 40));
    if (r.statusCode != 200) throw Exception('Backend ${r.statusCode}: ${r.body}');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  Track _track(Map<String, dynamic> j, {String prefix = 'yt'}) {
    final yid = j['id'] as String?;
    final title = j['title'] as String? ?? '';
    final artist = j['artist'] as String? ?? '';
    return Track(
      id: yid != null ? '${prefix}_$yid' : 'sp_${title}_$artist'.hashCode.toString(),
      title: title,
      artist: artist,
      album: j['album'] as String? ?? '',
      durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
      coverUrl: j['coverUrl'] as String?,
      youtubeId: yid,
    );
  }

  Future<bool> healthy() async {
    try {
      await _get('/health');
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<List<Track>> search(String q) async {
    final j = await _get('/search', {'q': q}) as List;
    return j.map((e) => _track(Map<String, dynamic>.from(e as Map))).toList();
  }

  Future<List<Collection>> collections(String q, CollectionKind kind) async {
    final j = await _get('/collections', {'q': q, 'kind': kind.name}) as List;
    return [
      for (final e in j.cast<Map>())
        Collection(
          id: e['id'] as String,
          title: e['title'] as String? ?? '',
          subtitle: (e['subtitle'] as String?)?.isNotEmpty == true ? e['subtitle'] as String : (kind == CollectionKind.artist ? 'Artist' : 'Playlist'),
          coverUrl: e['coverUrl'] as String?,
          count: (e['count'] as num?)?.toInt() ?? 0,
          kind: kind,
        ),
    ];
  }

  Future<({String title, List<Track> tracks})> importPlaylist(String url, {bool spotify = false}) async {
    final j = Map<String, dynamic>.from(await _get(spotify ? '/spotify' : '/playlist', {'url': url}) as Map);
    final tracks = (j['tracks'] as List).map((e) => _track(Map<String, dynamic>.from(e as Map))).toList();
    return (title: j['title'] as String? ?? 'Imported playlist', tracks: tracks);
  }

  @override
  Future<Uri?> resolve(Track track) async {
    var id = track.youtubeId;
    id ??= (await _get('/match', {'title': track.title, 'artist': track.artist, 'durationMs': '${track.durationMs}'}) as Map)['id'] as String?;
    if (id == null) return null;
    await _get('/warm/$id'); // backend resolves the stream now → playback starts instantly
    return _u('/stream/$id');
  }
}
