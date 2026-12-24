import 'package:material_ui/material_ui.dart';

import '../data/models/track.dart';

/// Album art. Falls back to a quiet tinted placeholder when there is no image.
class CoverArt extends StatelessWidget {
  const CoverArt({super.key, required this.track, this.size, this.radius = 14, this.shadow = false});

  final Track? track;
  final double? size;
  final double radius;
  final bool shadow;

  /// YouTube's 4:3 thumbnails carry black bars top and bottom; zoom them away.
  static bool _letterboxed(String url) => url.contains('hqdefault') || url.contains('sddefault') || url.contains('/default.jpg');

  @override
  Widget build(BuildContext context) {
    final hue = track?.hue ?? 200;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final a = HSLColor.fromAHSL(1, hue, dark ? 0.35 : 0.55, dark ? 0.28 : 0.82).toColor();
    final b = HSLColor.fromAHSL(1, hue + 18, dark ? 0.4 : 0.6, dark ? 0.2 : 0.7).toColor();
    final url = track?.coverUrl;

    Widget image() {
      Widget img = Image.network(
        url!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => const SizedBox.shrink(),
        frameBuilder: (_, child, frame, sync) => AnimatedOpacity(opacity: frame == null && !sync ? 0 : 1, duration: const Duration(milliseconds: 250), child: child),
      );
      if (_letterboxed(url)) img = Transform.scale(scale: 1.34, child: img);
      return img;
    }

    Widget art = Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [a, b]))),
        Center(child: FractionallySizedBox(widthFactor: 0.34, heightFactor: 0.34, child: FittedBox(child: Icon(Icons.music_note_rounded, color: (dark ? Colors.white : Colors.black).withValues(alpha: 0.22))))),
        if (url != null) image(),
        // hairline so light covers don't bleed into the page
        DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), border: Border.all(color: Colors.black.withValues(alpha: 0.07)))),
      ],
    );

    art = ClipRRect(borderRadius: BorderRadius.circular(radius), child: art);
    if (shadow) {
      art = DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius), boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.5 : 0.22), blurRadius: 32, offset: const Offset(0, 14))]),
        child: art,
      );
    }
    return size == null ? art : SizedBox(width: size, height: size, child: art);
  }
}
