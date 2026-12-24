import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/collection.dart';
import '../models/track.dart';
import 'audio_provider.dart';

/// Talks to the optional self-hostable resolver in /backend.
class BackendProvider implements AudioProvider {
  /// [url] may carry an access key: `https://host?key=abc`. The key is split off and
  /// added to every request (including the audio stream URL), so nothing else in the
  /// app has to know about it.
  BackendProvider(String url) : this._(_split(url));
  BackendProvider._(({String base, String? key}) p)
      : base = p.base,
        key = p.key;

  final String base;
  final String? key;

  static ({String base, String? key}) _split(String url) {
    final raw = url.trim();
    final u = Uri.tryParse(raw);
    if (u == null || !u.hasScheme || u.host.isEmpty) return (base: raw.replaceAll(RegExp(r'/+$'), ''), key: null);
    final k = u.queryParameters['key'];
    return (base: '${u.scheme}://${u.authority}${u.path}'.replaceAll(RegExp(r'/+$'), ''), key: (k == null || k.isEmpty) ? null : k);
  }

  /// If the server can't read YouTube (bot check on a data-center IP, 401, down...) we
  /// stop asking it for audio for a few minutes, so tracks fall straight through to
  /// the next source instead of waiting on a failure every time.
  DateTime? _audioDownUntil;
  static const _cooldown = Duration(minutes: 5);

  @override
  String get name => 'Backend';

  Uri _u(String path, [Map<String, String>? q]) {
    final params = {...?q, 'key': ?key};
    return Uri.parse('$base$path').replace(queryParameters: params.isEmpty ? null : params);
  }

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

  // ── library sync ──────────────────────────────────────────────────────────

  Map<String, String> _syncHeaders(String code) => {'X-Sync-Code': code, 'content-type': 'application/json'};

  /// The saved library for this sync code (data is null for a brand-new code).
  Future<({int updatedAt, Map<String, dynamic>? data})> syncGet(String code) async {
    final r = await http.get(_u('/sync'), headers: _syncHeaders(code)).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) throw Exception('Server said ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    return (updatedAt: (j['updatedAt'] as num).toInt(), data: j['data'] == null ? null : Map<String, dynamic>.from(j['data'] as Map));
  }

  /// Saves the library. If another device saved first, [conflict] is true and
  /// [updatedAt]/[data] are what the server has now (merge, then try again).
  Future<({bool conflict, int updatedAt, Map<String, dynamic>? data})> syncPut(String code, int base, Map<String, dynamic> data) async {
    final r = await http.put(_u('/sync'), headers: _syncHeaders(code), body: jsonEncode({'baseUpdatedAt': base, 'data': data})).timeout(const Duration(seconds: 20));
    if (r.statusCode == 409) {
      final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
      return (conflict: true, updatedAt: (j['updatedAt'] as num).toInt(), data: j['data'] == null ? null : Map<String, dynamic>.from(j['data'] as Map));
    }
    if (r.statusCode != 200) throw Exception('Server said ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    return (conflict: false, updatedAt: (j['updatedAt'] as num).toInt(), data: null);
  }

  Future<({String title, List<Track> tracks})> importPlaylist(String url, {bool spotify = false}) async {
    final j = Map<String, dynamic>.from(await _get(spotify ? '/spotify' : '/playlist', {'url': url}) as Map);
    final tracks = (j['tracks'] as List).map((e) => _track(Map<String, dynamic>.from(e as Map))).toList();
    return (title: j['title'] as String? ?? 'Imported playlist', tracks: tracks);
  }

  @override
  Future<Uri?> resolve(Track track) async {
    final down = _audioDownUntil;
    if (down != null && DateTime.now().isBefore(down)) return null;
    try {
      var id = track.youtubeId;
      id ??= (await _get('/match', {'title': track.title, 'artist': track.artist, 'durationMs': '${track.durationMs}'}) as Map)['id'] as String?;
      if (id == null) return null;
      await _get('/warm/$id'); // backend resolves the stream now → playback starts instantly
      _audioDownUntil = null;
      return _u('/stream/$id');
    } catch (_) {
      _audioDownUntil = DateTime.now().add(_cooldown);
      return null;
    }
  }
}
