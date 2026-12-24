import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:just_audio_background/just_audio_background.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';

import 'app.dart';
import 'services/desktop.dart';
import 'services/sandbox_migration.dart';
import 'state/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android)) {
    // Now Playing widget + media keys / lock-screen controls.
    await JustAudioBackground.init(androidNotificationChannelId: 'com.musicme.playback', androidNotificationChannelName: 'Music Me playback');
  }
  // Desktop: libmpv engine — handles any format, fast seeking & network streaming.
  JustAudioMediaKit.ensureInitialized(macOS: true);
  await initDesktopWindow();
  final prefs = await SharedPreferences.getInstance();
  await migrateFromSandbox(prefs);
  runApp(ProviderScope(overrides: [prefsProvider.overrideWithValue(prefs)], child: const MusicMeApp()));
}
