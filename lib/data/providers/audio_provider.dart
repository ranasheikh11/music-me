import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

import '../../services/ytdlp.dart';
import '../models/collection.dart';
import '../models/track.dart';
import 'matcher.dart';

/// One audio source. Providers are tried in order by [ResolverChain].
abstract class AudioProvider {
  String get name;
  Future<Uri?> resolve(Track track);
}

class DirectUrlProvider implements AudioProvider {
  @override
  String get name => 'Direct';

  @override
  Future<Uri?> resolve(Track track) async => track.streamUrl == null ? null : Uri.parse(track.streamUrl!);
}

/// YouTube audio-only streams (never downloads video).
/// Browsers block this (CORS) — on web it needs the optional resolver backend.
class YouTubeProvider implements AudioProvider {
  YoutubeExplode? _client;
  YoutubeExplode get _yt => _client ??= YoutubeExplode();

  static bool get supported => !kIsWeb;
  static bool isPlaylistUrl(String url) => PlaylistId.parsePlaylistId(url) != null;

  @override
  String get name => 'YouTube';

  Track _toTrack(Video v) => Track(
        id: 'yt_${v.id.value}',
        title: v.title,
        artist: v.author,
        durationMs: v.duration?.inMilliseconds ?? 0,
        coverUrl: v.thumbnails.mediumResUrl,
        youtubeId: v.id.value,
      );

  Future<List<Track>> search(String query) async {
    final res = await _yt.search.search(query);
    return res.where((v) => !v.isLive).take(20).map(_toTrack).toList();
  }

  Future<List<Collection>> collections(String query, CollectionKind kind) async {
    final res = await _yt.search.searchContent(kind == CollectionKind.album ? '$query album' : query, filter: kind == CollectionKind.artist ? TypeFilters.channel : TypeFilters.playlist);
    String? cover(List<Thumbnail> t) {
      if (t.isEmpty) return null;
      final u = t.last.url.toString();
      return u.startsWith('//') ? 'https:$u' : u;
    }

    final out = <Collection>[];
    for (final r in res) {
      if (r is SearchPlaylist) {
        out.add(Collection(id: r.id.value, title: r.title, subtitle: 'Playlist', kind: kind, coverUrl: cover(r.thumbnails), count: r.videoCount));
      } else if (r is SearchChannel) {
        out.add(Collection(id: r.id.value, title: r.name, subtitle: 'Artist', kind: kind, coverUrl: cover(r.thumbnails)));
      }
    }
    return out;
  }

  /// Returns the playlist title and its tracks, or throws if the link is invalid.
  Future<({String title, List<Track> tracks})> importPlaylist(String url) async {
    final id = PlaylistId.parsePlaylistId(url);
    if (id == null) throw const FormatException('Not a YouTube playlist link');
    final info = await _yt.playlists.get(id);
    final videos = await _yt.playlists.getVideos(id).take(200).toList();
    return (title: info.title, tracks: videos.map(_toTrack).toList());
  }

  @override
  Future<Uri?> resolve(Track track) async {
    if (!supported) return null;
    final vid = track.youtubeId ?? await _match(track);
    if (vid == null) return null;
    final manifest = await _yt.videos.streams.getManifest(vid);
    final audio = manifest.audioOnly;
    if (audio.isEmpty) return null;
    final m4a = audio.where((s) => s.container == StreamContainer.mp4).toList();
    final pick = m4a.isNotEmpty
        ? (m4a..sort((a, b) => b.bitrate.compareTo(a.bitrate))).first
        : audio.withHighestBitrate();
    return pick.url;
  }

  /// Best YouTube video id for a song that only has title/artist (e.g. imported lists).
  Future<String?> matchId(Track wanted) => _match(wanted);

  Future<String?> _match(Track wanted) async {
    final results = await search('${wanted.artist} ${wanted.title} audio');
    if (results.isEmpty) return null;
    results.sort((a, b) => scoreCandidate(wanted, b).compareTo(scoreCandidate(wanted, a)));
    return results.first.youtubeId;
  }
}

/// Audio via yt-dlp running on this computer (see services/ytdlp.dart).
class YtDlpProvider implements AudioProvider {
  YtDlpProvider(this.matcher);
  final YouTubeProvider matcher;

  @override
  String get name => 'yt-dlp (this device)';

  @override
  Future<Uri?> resolve(Track track) async {
    if (!YtDlp.supported) return null;
    final id = track.youtubeId ?? await matcher.matchId(track);
    if (id == null) return null;
    return YtDlp.instance.audioUrl(id);
  }
}

/// Turns a raw yt-dlp / download failure into something a person can act on.
String friendlyEngineError(Object e) {
  final m = e.toString().replaceFirst('Exception: ', '').replaceFirst('TimeoutException: ', '');
  final l = m.toLowerCase();
  if (l.contains('not a bot') || l.contains('sign in to confirm')) {
    return 'YouTube is asking this connection to prove it is not a bot. Try another network (turn off any VPN) and play again.';
  }
  if (l.contains('socketexception') || l.contains('failed host lookup') || l.contains('download failed') || l.contains('clientexception') || l.contains('timed out') || l.contains('future not completed')) {
    return "Couldn't reach the internet to set up the music engine. Check your connection, then open Settings → Music engine → Try again.";
  }
  if (l.contains('operation not permitted') || l.contains('permission denied')) {
    return "macOS stopped the music engine from running. In Terminal run: xattr -dr com.apple.quarantine \"/Applications/Music Me.app\" then reopen the app.";
  }
  return 'Music engine problem: $m';
}

class ResolveException implements Exception {
  ResolveException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Tries each provider in order, caches resolved URLs (they expire after a few
/// hours) and retries transient failures with exponential backoff.
class ResolverChain {
  ResolverChain(this.providers);

  final List<AudioProvider> providers;
  final Map<String, ({Uri uri, DateTime at})> _cache = {};
  static const _ttl = Duration(hours: 5);

  Future<Uri> resolve(Track track) async {
    final hit = _cache[track.id];
    if (hit != null && DateTime.now().difference(hit.at) < _ttl) return hit.uri;

    String? why; // the most useful reason, shown if every source fails
    for (final p in providers) {
      // The on-device engine may still be downloading on a first launch: give it
      // the time it needs instead of giving up after 20 seconds.
      final wait = p is YtDlpProvider ? const Duration(minutes: 4) : const Duration(seconds: 20);
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          final uri = await p.resolve(track).timeout(wait);
          if (uri != null) {
            _cache[track.id] = (uri: uri, at: DateTime.now());
            return uri;
          }
          break; // provider has nothing for this track → next provider
        } catch (e) {
          if (p is YtDlpProvider) why = friendlyEngineError(e);
          await Future<void>.delayed(Duration(milliseconds: 400 * (1 << attempt)));
        }
      }
    }
    throw ResolveException(kIsWeb && track.streamUrl == null
        ? 'This song needs the desktop app or the resolver backend — browsers block YouTube.'
        : (why ?? 'Source temporarily unavailable. Try again in a moment.'));
  }
}
