import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class HudData {
  const HudData(this.icon, this.text, {this.value, this.id = 0});
  final IconData icon;
  final String text;
  final double? value; // 0..1 shows a level bar
  final int id;
}

/// Small on-screen confirmation for keyboard actions (volume, mute, like...).
class HudController extends Notifier<HudData?> {
  Timer? _t;
  int _n = 0;

  @override
  HudData? build() {
    ref.onDispose(() => _t?.cancel());
    return null;
  }

  void show(IconData icon, String text, {double? value}) {
    state = HudData(icon, text, value: value, id: ++_n);
    _t?.cancel();
    _t = Timer(const Duration(milliseconds: 1300), () => state = null);
  }
}

final hudProvider = NotifierProvider<HudController, HudData?>(HudController.new);

class HudOverlay extends ConsumerWidget {
  const HudOverlay({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hud = ref.watch(hudProvider);
    return Stack(
      children: [
        child,
        Positioned(
          left: 0,
          right: 0,
          bottom: 110,
          child: IgnorePointer(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 160),
              opacity: hud == null ? 0 : 1,
              child: Center(child: hud == null ? const SizedBox.shrink() : _Pill(hud: hud)),
            ),
          ),
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.hud});
  final HudData hud;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xE60B2540),
        borderRadius: BorderRadius.circular(40),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(hud.icon, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          if (hud.value != null) ...[
            SizedBox(
              width: 110,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: hud.value, minHeight: 5, backgroundColor: Colors.white24, color: const Color(0xFF38BDF8)),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Text(hud.text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13.5, decoration: TextDecoration.none)),
        ],
      ),
    );
  }
}
