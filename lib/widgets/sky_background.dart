import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';

/// A calm vertical sky: lighter near the top, settling toward the horizon.
class SkyBackground extends StatelessWidget {
  const SkyBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [t.bgTop, t.bgBottom]))),
        child,
      ],
    );
  }
}
