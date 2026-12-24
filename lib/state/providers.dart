import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/models/collection.dart';
import '../data/models/track.dart';
import '../data/providers/audio_provider.dart';
import '../data/providers/backend_provider.dart';

final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('prefs not initialised'));

final youtubeProvider = Provider<YouTubeProvider>((ref) => YouTubeProvider());

class BackendUrlController extends Notifier<String> {
  static const _key = 'backend_url';
  @override
  // Defaults to the local resolver; clear the field in Settings to disable it.
  String build() => ref.read(prefsProvider).getString(_key) ?? const String.fromEnvironment('BACKEND_URL', defaultValue: 'http://localhost:8787');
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

/// Desktop: local YouTube first, backend as fallback. Web: backend only.
final resolverProvider = Provider<ResolverChain>((ref) {
  final backend = ref.watch(backendProvider);
  return ResolverChain([
    DirectUrlProvider(),
    ?backend, // chunked proxy: fastest start, seeking works
    if (YouTubeProvider.supported) ref.watch(youtubeProvider),
  ]);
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
