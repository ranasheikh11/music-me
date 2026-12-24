import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ScrollController, GlobalKey, NavigatorState;

class NavController extends Notifier<int> {
  @override
  int build() => 0;
  void go(int i) => state = i;
}

/// 0 = Home, 1 = Search, 2 = Library
final navProvider = NotifierProvider<NavController, int>(NavController.new);

/// Lets the sidebar scroll Home back to the top when Home is tapped.
final homeScrollProvider = Provider<ScrollController>((ref) {
  final c = ScrollController();
  ref.onDispose(c.dispose);
  return c;
});

/// Lets non-UI code (window service) pop any open pages, e.g. before entering mini mode.
final rootNavigatorKey = GlobalKey<NavigatorState>();
