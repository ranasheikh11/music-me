import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:ui' show Offset, Rect, Size;
import 'package:screen_retriever/screen_retriever.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../state/nav.dart';
import '../state/player_controller.dart';

bool get isDesktop => !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

const miniSize = Size(372, 84);
const _normalMin = Size(380, 560);

Future<void> initDesktopWindow() async {
  if (!isDesktop) return;
  await windowManager.ensureInitialized();
  await windowManager.waitUntilReadyToShow(
    const WindowOptions(size: Size(1240, 820), minimumSize: _normalMin, center: true, title: 'Music Me', titleBarStyle: TitleBarStyle.normal),
    () async {
      await windowManager.show();
      await windowManager.focus();
    },
  );
}

/// Desktop-only: floating always-on-top mini window (edge-snapping) + system tray.
/// State = "is the window currently in mini mode".
class DesktopController extends Notifier<bool> with WindowListener, TrayListener {
  Size? _savedSize;
  Offset? _savedPos;
  bool _snapping = false;

  @override
  bool build() {
    if (!isDesktop) return false;
    windowManager.addListener(this);
    trayManager.addListener(this);
    _initTray();
    ref.listen(playerProvider.select((s) => (s.current?.title, s.playing)), (_, _) => _refreshMenu());
    ref.onDispose(() {
      windowManager.removeListener(this);
      trayManager.removeListener(this);
    });
    return false;
  }

  // ───────────────────────── mini mode ─────────────────────────

  Future<void> toggleMini() => state ? exitMini() : enterMini();

  Future<void> enterMini() async {
    if (!isDesktop || state) return;
    _savedSize = await windowManager.getSize();
    _savedPos = await windowManager.getPosition();
    // Settings / full player are separate pages on top of the shell; close them
    // so the mini window shows the mini player and nothing else.
    rootNavigatorKey.currentState?.popUntil((r) => r.isFirst);
    state = true;
    await windowManager.setMinimumSize(const Size(300, 70));
    await windowManager.setResizable(false);
    await windowManager.setTitleBarStyle(TitleBarStyle.hidden, windowButtonVisibility: false);
    await windowManager.setSize(miniSize);
    await windowManager.setAlwaysOnTop(true);
    final r = await _screenRect();
    await windowManager.setPosition(Offset(r.right - miniSize.width - 12, r.bottom - miniSize.height - 12));
    await windowManager.show();
    await windowManager.focus();
  }

  // ───────────────────────── window size shortcuts ─────────────────────────

  Future<void> toggleFullScreen() async {
    if (!isDesktop || state) return;
    await windowManager.setFullScreen(!await windowManager.isFullScreen());
  }

  /// "Zoom" on macOS: fill the screen / go back to the previous size.
  Future<void> toggleMaximize() async {
    if (!isDesktop || state) return;
    if (await windowManager.isFullScreen()) {
      await windowManager.setFullScreen(false);
    } else if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
    } else {
      await windowManager.maximize();
    }
  }

  /// Minimize. While music is playing we show the mini player instead of
  /// hiding the app away in the Dock.
  Future<void> minimizeWindow() async {
    if (!isDesktop) return;
    if (!state && ref.read(playerProvider).playing) {
      await enterMini();
    } else if (!state) {
      await windowManager.minimize();
    }
  }

  /// Covers the yellow button and Cmd+M too.
  @override
  void onWindowMinimize() async {
    if (state || !ref.read(playerProvider).playing) return;
    await windowManager.restore();
    await enterMini();
  }

  Future<void> leaveFullScreen() async {
    if (!isDesktop || state) return;
    if (await windowManager.isFullScreen()) await windowManager.setFullScreen(false);
  }

  Future<void> exitMini() async {
    if (!isDesktop || !state) return;
    state = false;
    await windowManager.setAlwaysOnTop(false);
    await windowManager.setTitleBarStyle(TitleBarStyle.normal);
    await windowManager.setResizable(true);
    await windowManager.setMinimumSize(_normalMin);
    await windowManager.setSize(_savedSize ?? const Size(1240, 820));
    if (_savedPos != null) await windowManager.setPosition(_savedPos!);
    await windowManager.show();
    await windowManager.focus();
  }

  Future<Rect> _screenRect() async {
    final d = await screenRetriever.getPrimaryDisplay();
    final p = d.visiblePosition ?? Offset.zero;
    final s = d.visibleSize ?? d.size;
    return Rect.fromLTWH(p.dx, p.dy, s.width, s.height);
  }

  /// Snap to a screen edge when released close to it.
  @override
  void onWindowMoved() async {
    if (!state || _snapping) return;
    _snapping = true;
    try {
      final r = await _screenRect();
      final pos = await windowManager.getPosition();
      const snap = 32.0, margin = 12.0;
      var x = pos.dx, y = pos.dy;
      if ((pos.dx - r.left).abs() < snap) x = r.left + margin;
      if ((r.right - (pos.dx + miniSize.width)).abs() < snap) x = r.right - miniSize.width - margin;
      if ((pos.dy - r.top).abs() < snap) y = r.top + margin;
      if ((r.bottom - (pos.dy + miniSize.height)).abs() < snap) y = r.bottom - miniSize.height - margin;
      if (x != pos.dx || y != pos.dy) await windowManager.setPosition(Offset(x, y), animate: true);
    } finally {
      _snapping = false;
    }
  }

  // ───────────────────────── tray ─────────────────────────

  Future<void> _initTray() async {
    try {
      await trayManager.setIcon(Platform.isMacOS ? 'assets/tray_mac.png' : 'assets/tray.png', isTemplate: Platform.isMacOS);
      await trayManager.setToolTip('Music Me');
      await _refreshMenu();
    } catch (_) {
      // Tray is a nice-to-have; never block the app on it.
    }
  }

  Future<void> _refreshMenu() async {
    final s = ref.read(playerProvider);
    try {
      await trayManager.setContextMenu(Menu(items: [
        MenuItem(key: 'title', label: s.current == null ? 'Nothing playing' : '${s.current!.title} — ${s.current!.artist}', disabled: true),
        MenuItem.separator(),
        MenuItem(key: 'toggle', label: s.playing ? 'Pause' : 'Play'),
        MenuItem(key: 'next', label: 'Next'),
        MenuItem(key: 'prev', label: 'Previous'),
        MenuItem.separator(),
        MenuItem(key: 'mini', label: state ? 'Back to full window' : 'Mini player'),
        MenuItem(key: 'show', label: 'Show Music Me'),
        MenuItem.separator(),
        MenuItem(key: 'quit', label: 'Quit'),
      ]));
    } catch (_) {}
  }

  @override
  void onTrayIconMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayIconRightMouseDown() => trayManager.popUpContextMenu();

  @override
  void onTrayMenuItemClick(MenuItem menuItem) async {
    final p = ref.read(playerProvider.notifier);
    switch (menuItem.key) {
      case 'toggle':
        p.togglePlay();
      case 'next':
        p.next();
      case 'prev':
        p.previous();
      case 'mini':
        await toggleMini();
        _refreshMenu();
      case 'show':
        if (state) await exitMini();
        await windowManager.show();
        await windowManager.focus();
      case 'quit':
        await trayManager.destroy();
        await windowManager.destroy();
    }
  }
}

final desktopProvider = NotifierProvider<DesktopController, bool>(DesktopController.new);

