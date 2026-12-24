import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

/// Earlier macOS builds ran inside the App Sandbox, which keeps saved data (liked songs,
/// playlists, history, settings) in a private container. The app now runs unsandboxed so it
/// can launch yt-dlp, and would otherwise look empty. Copy the old data over, once.
Future<void> migrateFromSandbox(SharedPreferences prefs) async {
  if (kIsWeb || !Platform.isMacOS) return;
  if (Platform.environment.containsKey('APP_SANDBOX_CONTAINER_ID')) return; // still sandboxed
  if (prefs.getBool('migrated_from_sandbox') == true) return;
  try {
    final home = Platform.environment['HOME'];
    if (home == null) return;
    final old = File('$home/Library/Containers/com.example.musicMe/Data/Library/Preferences/com.example.musicMe.plist');
    if (!old.existsSync() || prefs.containsKey('library_v1')) {
      await prefs.setBool('migrated_from_sandbox', true);
      return;
    }
    final r = await Process.run('/usr/bin/plutil', ['-convert', 'json', '-o', '-', old.path]);
    if (r.exitCode != 0) return;
    final data = jsonDecode(r.stdout as String) as Map<String, dynamic>;
    var n = 0;
    for (final e in data.entries) {
      if (!e.key.startsWith('flutter.')) continue;
      final k = e.key.substring('flutter.'.length);
      if (k.startsWith('home_') || k == 'trending_v1') continue; // caches, they refill themselves
      final v = e.value;
      if (v is String) {
        await prefs.setString(k, v);
      } else if (v is bool) {
        await prefs.setBool(k, v);
      } else if (v is int) {
        await prefs.setInt(k, v);
      } else if (v is double) {
        await prefs.setDouble(k, v);
      } else if (v is List) {
        await prefs.setStringList(k, v.cast<String>());
      } else {
        continue;
      }
      n++;
    }
    await prefs.setBool('migrated_from_sandbox', true);
    debugPrint('[migrate] copied $n saved settings from the old sandbox container');
  } catch (e) {
    debugPrint('[migrate] skipped: $e');
  }
}
