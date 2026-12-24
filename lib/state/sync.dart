import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'library_controller.dart';
import 'providers.dart';

class SyncState {
  const SyncState({this.code, this.status = '', this.busy = false, this.lastSync});
  final String? code;
  final String status;
  final bool busy;
  final DateTime? lastSync;

  bool get on => code != null;

  SyncState copyWith({String? status, bool? busy, DateTime? lastSync}) => SyncState(code: code, status: status ?? this.status, busy: busy ?? this.busy, lastSync: lastSync ?? this.lastSync);
}

/// Keeps recents, playlists and favourites in step across devices through the user's
/// own server. Local data stays the source of truth; the server is a safe copy.
class SyncController extends Notifier<SyncState> {
  static const _codeKey = 'sync_code';
  static const _atKey = 'sync_server_at'; // server timestamp we last saw/produced
  static const _dirtyKey = 'sync_dirty'; // local changes the server hasn't got yet

  Timer? _debounce;

  @override
  SyncState build() {
    final prefs = ref.read(prefsProvider);
    final code = prefs.getString(_codeKey);
    // Every user-made change schedules an upload a few seconds later.
    ref.read(libraryProvider.notifier).onUserChange = _changed;
    ref.onDispose(() => _debounce?.cancel());
    if (code != null) Future<void>.delayed(const Duration(seconds: 2), syncNow);
    return SyncState(code: code, status: code == null ? '' : 'Sync is on');
  }

  /// A fresh, unguessable code (24 letters/digits, ~120 bits).
  static String newCode() {
    const alphabet = 'abcdefghjkmnpqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(24, (_) => alphabet[r.nextInt(alphabet.length)]).join();
  }

  Future<void> enable(String code) async {
    final prefs = ref.read(prefsProvider);
    await prefs.setString(_codeKey, code.trim());
    await prefs.setInt(_atKey, 0);
    await prefs.setBool(_dirtyKey, true); // whatever is on this device must reach the server too
    state = SyncState(code: code.trim(), status: 'Connecting…');
    await syncNow();
  }

  Future<void> disable() async {
    _debounce?.cancel();
    final prefs = ref.read(prefsProvider);
    await prefs.remove(_codeKey);
    await prefs.remove(_atKey);
    await prefs.remove(_dirtyKey);
    state = const SyncState();
  }

  void _changed() {
    if (!state.on) return;
    ref.read(prefsProvider).setBool(_dirtyKey, true);
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 4), syncNow);
  }

  Future<void> syncNow() async {
    final code = state.code;
    if (code == null || state.busy) return;
    final backend = ref.read(backendProvider);
    if (backend == null) {
      state = state.copyWith(status: 'Add your server address above to sync');
      return;
    }
    final prefs = ref.read(prefsProvider);
    final lib = ref.read(libraryProvider.notifier);
    state = state.copyWith(busy: true, status: 'Syncing…');
    try {
      var remote = await backend.syncGet(code);
      var seen = prefs.getInt(_atKey) ?? 0;
      var dirty = prefs.getBool(_dirtyKey) ?? false;

      if (remote.data != null && remote.updatedAt != seen) {
        // The server has something this device hasn't seen.
        if (dirty && !lib.isEmpty) {
          lib.mergeRemote(remote.data!); // both changed: keep everything
        } else {
          lib.applyRemote(remote.data!);
          dirty = false;
        }
        seen = remote.updatedAt;
        await prefs.setInt(_atKey, seen);
      }

      if (dirty || remote.data == null) {
        if (remote.data == null && lib.isEmpty) {
          await prefs.setBool(_dirtyKey, false);
        } else {
          for (var attempt = 0; attempt < 2; attempt++) {
            final put = await backend.syncPut(code, seen, lib.toSyncMap());
            if (!put.conflict) {
              await prefs.setInt(_atKey, put.updatedAt);
              await prefs.setBool(_dirtyKey, false);
              break;
            }
            if (put.data != null) lib.mergeRemote(put.data!); // raced with another device; merge, retry
            seen = put.updatedAt;
          }
        }
      }
      state = state.copyWith(busy: false, status: 'Up to date', lastSync: DateTime.now());
    } catch (e) {
      state = state.copyWith(busy: false, status: "Couldn't reach the server. Will try again on your next change.");
    }
  }
}

final syncProvider = NotifierProvider<SyncController, SyncState>(SyncController.new);
