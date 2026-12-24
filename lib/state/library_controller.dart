import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../data/models/playlist.dart';
import '../data/models/track.dart';
import 'providers.dart';

class LibraryState {
  const LibraryState({this.liked = const [], this.playlists = const [], this.history = const []});
  final List<Track> liked;
  final List<Playlist> playlists;
  final List<Track> history;

  bool isLiked(Track t) => liked.any((e) => e.id == t.id);

  LibraryState copyWith({List<Track>? liked, List<Playlist>? playlists, List<Track>? history}) =>
      LibraryState(liked: liked ?? this.liked, playlists: playlists ?? this.playlists, history: history ?? this.history);
}

class LibraryController extends Notifier<LibraryState> {
  static const _key = 'library_v1';

  /// Called after every change the user makes (not for data pulled from the server).
  void Function()? onUserChange;

  @override
  LibraryState build() {
    final raw = ref.read(prefsProvider).getString(_key);
    if (raw == null) return const LibraryState();
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      List<Track> tracks(String k) =>
          (j[k] as List? ?? []).map((e) => Track.fromJson(Map<String, dynamic>.from(e as Map))).toList();
      return LibraryState(
        liked: tracks('liked'),
        history: tracks('history'),
        playlists: (j['playlists'] as List? ?? []).map((e) => Playlist.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
      );
    } catch (_) {
      return const LibraryState();
    }
  }

  Map<String, dynamic> _toMap(LibraryState s) => {
        'liked': s.liked.map((t) => t.toJson()).toList(),
        'history': s.history.map((t) => t.toJson()).toList(),
        'playlists': s.playlists.map((p) => p.toJson()).toList(),
      };

  LibraryState _fromMap(Map<String, dynamic> j) {
    List<Track> tracks(String k) => (j[k] as List? ?? []).map((e) => Track.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    return LibraryState(
      liked: tracks('liked'),
      history: tracks('history'),
      playlists: (j['playlists'] as List? ?? []).map((e) => Playlist.fromJson(Map<String, dynamic>.from(e as Map))).toList(),
    );
  }

  void _persist(LibraryState s) => ref.read(prefsProvider).setString(_key, jsonEncode(_toMap(s)));

  void _set(LibraryState s) {
    state = s;
    _persist(s);
    onUserChange?.call();
  }

  /// What gets uploaded when sync is on.
  Map<String, dynamic> toSyncMap() => _toMap(state);

  bool get isEmpty => state.liked.isEmpty && state.history.isEmpty && state.playlists.isEmpty;

  /// Take the server's copy as-is (nothing here was changed locally).
  void applyRemote(Map<String, dynamic> j) {
    final s = _fromMap(j);
    state = s;
    _persist(s);
  }

  /// Combine this device's library with the server's, losing nothing.
  void mergeRemote(Map<String, dynamic> j) {
    final r = _fromMap(j);
    List<Track> union(List<Track> mine, List<Track> theirs) => [...mine, ...theirs.where((t) => !mine.any((m) => m.id == t.id))];
    final ids = state.playlists.map((p) => p.id).toSet();
    _set(LibraryState(
      liked: union(state.liked, r.liked),
      history: union(state.history, r.history).take(50).toList(),
      playlists: [...state.playlists, ...r.playlists.where((p) => !ids.contains(p.id))],
    ));
  }

  void toggleLike(Track t) {
    final liked = state.isLiked(t) ? state.liked.where((e) => e.id != t.id).toList() : [t, ...state.liked];
    _set(state.copyWith(liked: liked));
  }

  void addHistory(Track t) {
    final h = [t, ...state.history.where((e) => e.id != t.id)].take(50).toList();
    _set(state.copyWith(history: h));
  }

  String exportJson() => jsonEncode({
        'app': 'music_me',
        'version': 1,
        'liked': state.liked.map((t) => t.toJson()).toList(),
        'playlists': state.playlists.map((p) => p.toJson()).toList(),
      });

  /// Merges a backup into the library. Returns how many playlists were added.
  int importJson(String src) {
    final j = jsonDecode(src) as Map<String, dynamic>;
    if (j['app'] != 'music_me') throw const FormatException('Not a Music Me backup');
    final liked = (j['liked'] as List? ?? []).map((e) => Track.fromJson(Map<String, dynamic>.from(e as Map)));
    final merged = [...state.liked, ...liked.where((t) => !state.isLiked(t))];
    final incoming = (j['playlists'] as List? ?? []).map((e) => Playlist.fromJson(Map<String, dynamic>.from(e as Map))).toList();
    var n = 0;
    final added = <Playlist>[];
    for (final p in incoming) {
      if (state.playlists.any((e) => e.id == p.id)) continue;
      added.add(p);
      n++;
    }
    _set(state.copyWith(liked: merged, playlists: [...state.playlists, ...added]));
    return n;
  }

  /// Adds device files to the "On this device" playlist (created if missing).
  String addLocalTracks(List<Track> tracks) {
    const name = 'On this device';
    final existing = state.playlists.where((p) => p.name == name && !p.imported).toList();
    final id = existing.isEmpty ? createPlaylist(name) : existing.first.id;
    for (final t in tracks) {
      addToPlaylist(id, t);
    }
    return id;
  }

  void clearHistory() => _set(state.copyWith(history: const []));

  String createPlaylist(String name, {List<Track> tracks = const [], bool imported = false}) {
    final id = 'pl_${DateTime.now().microsecondsSinceEpoch}';
    final p = Playlist(id: id, name: name.trim().isEmpty ? 'Untitled playlist' : name.trim(), tracks: tracks, imported: imported);
    _set(state.copyWith(playlists: [...state.playlists, p]));
    return id;
  }

  void _update(String id, Playlist Function(Playlist) f) =>
      _set(state.copyWith(playlists: [for (final p in state.playlists) p.id == id ? f(p) : p]));

  void renamePlaylist(String id, String name) {
    if (name.trim().isEmpty) return;
    _update(id, (p) => p.copyWith(name: name.trim()));
  }

  void deletePlaylist(String id) => _set(state.copyWith(playlists: state.playlists.where((p) => p.id != id).toList()));

  /// Returns false when the track was already in the playlist.
  bool addToPlaylist(String id, Track t) {
    final p = state.playlists.firstWhere((p) => p.id == id);
    if (p.tracks.any((e) => e.id == t.id)) return false;
    _update(id, (p) => p.copyWith(tracks: [...p.tracks, t]));
    return true;
  }

  void removeFromPlaylist(String id, Track t) =>
      _update(id, (p) => p.copyWith(tracks: p.tracks.where((e) => e.id != t.id).toList()));

  void reorderPlaylist(String id, int oldIndex, int newIndex) {
    _update(id, (p) {
      final l = [...p.tracks];
      l.insert(newIndex, l.removeAt(oldIndex));
      return p.copyWith(tracks: l);
    });
  }
}

final libraryProvider = NotifierProvider<LibraryController, LibraryState>(LibraryController.new);

class ThemeModeController extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';
  @override
  ThemeMode build() {
    final i = ref.read(prefsProvider).getInt(_key) ?? 0;
    return ThemeMode.values[i.clamp(0, 2)];
  }

  void set(ThemeMode m) {
    state = m;
    ref.read(prefsProvider).setInt(_key, m.index);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(ThemeModeController.new);
