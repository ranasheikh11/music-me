import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/shell/app_shell.dart';
import 'services/desktop.dart';
import 'services/shortcuts.dart';
import 'services/web_pip.dart';
import 'state/library_controller.dart';
import 'state/nav.dart';
import 'widgets/hud.dart';

class MusicMeApp extends ConsumerWidget {
  const MusicMeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.read(desktopProvider); // tray + mini window
    ref.read(webPipProvider); // media session + PiP (web)
    ref.read(shortcutsProvider); // global keyboard shortcuts
    return MaterialApp(
      title: 'Music Me',
      navigatorKey: rootNavigatorKey,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: ref.watch(themeModeProvider),
      builder: (context, child) => HudOverlay(child: child ?? const SizedBox.shrink()),
      home: const AppShell(),
    );
  }
}
