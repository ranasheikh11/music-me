import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../state/library_controller.dart';
import '../state/player_controller.dart';
import '../widgets/hud.dart';
import 'desktop.dart';

/// App-wide keyboard shortcuts.
///
/// Registered on [HardwareKeyboard] rather than a focus node, so they work on
/// every screen (player, settings, dialogs closed) and in the mini window,
/// no matter what currently has focus. Combos with Cmd/Ctrl/Alt are never
/// touched, so normal Mac shortcuts (Cmd+Q, Cmd+W, Cmd+M, Cmd+Tab...) still work.
final shortcutsProvider = Provider<void>((ref) {
  bool onKey(KeyEvent e) {
    if (e is KeyUpEvent) return false;
    final kb = HardwareKeyboard.instance;
    if (kb.isMetaPressed || kb.isControlPressed || kb.isAltPressed) return false;
    // Typing in a text field must keep its keys.
    final focus = FocusManager.instance.primaryFocus;
    if (focus?.context?.findAncestorWidgetOfExactType<EditableText>() != null) return false;

    final p = ref.read(playerProvider.notifier);
    final s = ref.read(playerProvider);
    final k = e.logicalKey;
    final repeat = e is KeyRepeatEvent;

    if (k == LogicalKeyboardKey.arrowLeft) {
      p.seekBy(const Duration(seconds: -5));
    } else if (k == LogicalKeyboardKey.arrowRight) {
      p.seekBy(const Duration(seconds: 5));
    } else if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.arrowDown) {
      final base = s.muted ? 0.0 : s.volume;
      final v = ((base + (k == LogicalKeyboardKey.arrowUp ? 0.1 : -0.1)) * 10).round() / 10;
      final nv = v.clamp(0, 1).toDouble();
      debugPrint('[kbd] volume -> ${(nv * 100).round()}%');
      p.setVolume(nv);
      ref.read(hudProvider.notifier).show(nv == 0 ? Icons.volume_off_rounded : (nv < 0.5 ? Icons.volume_down_rounded : Icons.volume_up_rounded), '${(nv * 100).round()}%', value: nv);
    } else if (repeat) {
      return false;
    } else if (k == LogicalKeyboardKey.space) {
      p.togglePlay();
    } else if (k == LogicalKeyboardKey.keyM) {
      p.toggleMute();
      final m = ref.read(playerProvider).muted;
      ref.read(hudProvider.notifier).show(m ? Icons.volume_off_rounded : Icons.volume_up_rounded, m ? 'Muted' : 'Unmuted');
    } else if (k == LogicalKeyboardKey.keyS) {
      p.toggleShuffle();
      ref.read(hudProvider.notifier).show(Icons.shuffle_rounded, ref.read(playerProvider).shuffle ? 'Shuffle on' : 'Shuffle off');
    } else if (k == LogicalKeyboardKey.keyR) {
      p.cycleRepeat();
    } else if (k == LogicalKeyboardKey.keyN) {
      p.next();
    } else if (k == LogicalKeyboardKey.keyP) {
      p.previous();
    } else if (k == LogicalKeyboardKey.keyI) {
      if (isDesktop) ref.read(desktopProvider.notifier).toggleMini();
    } else if (k == LogicalKeyboardKey.keyF) {
      if (isDesktop) ref.read(desktopProvider.notifier).toggleFullScreen();
    } else if (k == LogicalKeyboardKey.keyZ) {
      if (isDesktop) ref.read(desktopProvider.notifier).toggleMaximize();
    } else if (k == LogicalKeyboardKey.keyH) {
      if (isDesktop) ref.read(desktopProvider.notifier).minimizeWindow();
    } else if (k == LogicalKeyboardKey.escape) {
      if (!isDesktop) return false;
      ref.read(desktopProvider.notifier).leaveFullScreen();
      return false; // don't swallow Esc: dialogs and menus still need it
    } else if (k == LogicalKeyboardKey.keyL) {
      final t = s.current;
      if (t != null) {
        ref.read(libraryProvider.notifier).toggleLike(t);
        final on = ref.read(libraryProvider).isLiked(t);
        ref.read(hudProvider.notifier).show(on ? Icons.favorite_rounded : Icons.favorite_border_rounded, on ? 'Added to liked' : 'Removed from liked');
      }
    } else {
      return false;
    }
    return true;
  }

  HardwareKeyboard.instance.addHandler(onKey);
  ref.onDispose(() => HardwareKeyboard.instance.removeHandler(onKey));
});
