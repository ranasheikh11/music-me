import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'features/setup/engine_gate.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/shell/app_shell.dart';
import 'services/desktop.dart';
import 'services/selftest.dart';
import 'services/shortcuts.dart';
import 'services/web_pip.dart';
import 'state/library_controller.dart';
import 'state/nav.dart';
import 'state/providers.dart';
import 'state/sync.dart';
import 'widgets/hud.dart';

class MusicMeApp extends ConsumerWidget {
  const MusicMeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(desktopProvider); // tray + mini window
    ref.read(webPipProvider); // media session + PiP (web)
    ref.read(shortcutsProvider); // global keyboard shortcuts
    ref.read(ytdlpWarmupProvider); // fetch + warm up yt-dlp in the background
    ref.read(selftestProvider); // no-op unless built with MUSIC_ME_SELFTEST
    ref.read(syncProvider); // library sync (only active once turned on in Settings)
    return MaterialApp(
      title: 'Music Me',
      navigatorKey: rootNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      builder: (context, child) => EngineGate(child: HudOverlay(child: child ?? const SizedBox.shrink())),
      home: const AppShell(),
    );
  }
}
