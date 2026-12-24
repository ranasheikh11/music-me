import 'dart:async';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/collection.dart';
import '../data/models/track.dart';
import '../data/providers/audio_provider.dart';
import '../data/providers/backend_provider.dart';
import '../services/ytdlp.dart';

final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('prefs not initialised'));

final youtubeProvider = Provider<YouTubeProvider>((ref) => YouTubeProvider());

class BackendUrlController extends Notifier<String> {
  static const _key = 'backend_url';
  @override
  // Defaults to the local resolver; clear the field in Settings to disable it.
  String build() => ref.read(prefsProvider).getString(_key) ?? const String.fromEnvironment('BACKEND_URL', defaultValue: kIsWeb ? 'http://localhost:8787' : 'https://music-me.187-77-178-124.sslip.io');
  void set(String v) {
    state = v.trim();
    ref.read(prefsProvider).setString(_key, state);
  }
}

final backendUrlProvider = NotifierProvider<BackendUrlController, String>(BackendUrlController.new);

final backendProvider = Provider<BackendProvider?>((ref) {
  final url = ref.watch(backendUrlProvider);
  return url.isEmpty ? null : BackendProvider(url);
});

/// Desktop: yt-dlp on this device first (the user's own connection isn't blocked),
/// then the optional backend, then the built-in YouTube client. Web: backend only.
final resolverProvider = Provider<ResolverChain>((ref) {
  final backend = ref.watch(backendProvider);
  final yt = ref.watch(youtubeProvider);
  return ResolverChain([
    DirectUrlProvider(),
    if (YtDlp.supported) YtDlpProvider(yt),
    ?backend, // chunked proxy; only useful if the server can reach YouTube
    if (YouTubeProvider.supported) yt,
  ]);
});

/// Gets yt-dlp downloaded and warmed up as soon as the app opens, so the first
/// song doesn't have to wait for it.
final ytdlpWarmupProvider = Provider<void>((ref) {
  if (!YtDlp.supported) return;
  unawaited(() async {
    try {
      await YtDlp.instance.ensure();
    } catch (e) {
      debugPrint('[ytdlp] $e');
    }
  }());
});

/// Search & import across whatever remote sources are available.
class RemoteSources {
  RemoteSources(this.yt, this.backend);
  final YouTubeProvider yt;
  final BackendProvider? backend;

  bool get canSearch => YouTubeProvider.supported || backend != null;
  bool get canImportSpotify => backend != null;

  Future<List<Track>> search(String q) async {
    if (YouTubeProvider.supported) {
      try {
        final r = await yt.search(q);
        if (r.isNotEmpty || backend == null) return r;
      } catch (_) {
        if (backend == null) rethrow;
      }
    }
    return backend!.search(q);
  }

  Future<List<Collection>> collections(String q, CollectionKind kind) async {
    if (backend != null) {
      try {
        final r = await backend!.collections(q, kind);
        if (r.isNotEmpty || !YouTubeProvider.supported) return r;
      } catch (_) {
        if (!YouTubeProvider.supported) rethrow;
      }
    }
    return yt.collections(q, kind);
  }

  Future<({String title, List<Track> tracks})> importPlaylist(String url, {bool spotify = false}) async {
    if (spotify) return backend!.importPlaylist(url, spotify: true);
    // Best reader first: yt-dlp on this device (the built-in client returns empty lists).
    if (YtDlp.supported) {
      try {
        final r = await YtDlp.instance.playlist(url);
        if (r.tracks.isNotEmpty) return r;
      } catch (_) {}
    }
    // The backend (yt-dlp) is the more reliable reader of playlists; the local
    // YouTube client sometimes returns an empty list without an error.
    if (backend != null) {
      try {
        final r = await backend!.importPlaylist(url);
        if (r.tracks.isNotEmpty || !YouTubeProvider.supported) return r;
      } catch (_) {
        if (!YouTubeProvider.supported) rethrow;
      }
    }
    return yt.importPlaylist(url);
  }
}

final remoteProvider = Provider<RemoteSources>((ref) => RemoteSources(ref.watch(youtubeProvider), ref.watch(backendProvider)));
