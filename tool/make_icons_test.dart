// Builds every icon PNG from assets/icons/source_logo.png (the neon headphones "M").
// Run:  flutter test tool/make_icons_test.dart   then   dart run flutter_launcher_icons
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

// The part of the 630x630 source that holds the artwork (square, a little air around it).
const _crop = ui.Rect.fromLTWH(104, 84, 424, 424);
const _bg = ui.Color(0xFF0C0630); // the picture's own background, for the edges

Future<ui.Image> _source() async {
  final bytes = File('assets/icons/source_logo.png').readAsBytesSync();
  final codec = await ui.instantiateImageCodec(bytes);
  return (await codec.getNextFrame()).image;
}

Future<void> _save(String path, ui.Image img) async {
  final data = (await img.toByteData(format: ui.ImageByteFormat.png))!;
  File(path).writeAsBytesSync(data.buffer.asUint8List());
  stdout.writeln('wrote $path (${img.width}x${img.height})');
}

Future<ui.Image> _draw(int px, void Function(ui.Canvas, double) f) async {
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  f(c, px.toDouble());
  return rec.endRecording().toImage(px, px);
}

/// The artwork scaled into [dst], optionally clipped to a rounded square.
void _art(ui.Canvas c, ui.Image src, ui.Rect dst, {double? radius}) {
  c.save();
  if (radius != null) c.clipRRect(ui.RRect.fromRectAndRadius(dst, ui.Radius.circular(radius)), doAntiAlias: true);
  c.drawRect(dst, ui.Paint()..color = _bg);
  c.drawImageRect(src, _crop, dst, ui.Paint()..filterQuality = ui.FilterQuality.high..isAntiAlias = true);
  c.restore();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('render icons', () async {
    final src = await _source();

    // Full-bleed square: web, and the base for everything else.
    await _save('assets/icons/app_icon.png', await _draw(1024, (c, s) => _art(c, src, ui.Rect.fromLTWH(0, 0, s, s))));

    // Rounded corners: Windows / Linux.
    await _save('assets/icons/app_icon_round.png', await _draw(1024, (c, s) => _art(c, src, ui.Rect.fromLTWH(0, 0, s, s), radius: s * 0.2237)));

    // macOS: Apple's 824/1024 tile with margin and a soft shadow.
    await _save('assets/icons/app_icon_mac.png', await _draw(1024, (c, s) {
      final tile = ui.Rect.fromLTWH(s * 0.0977, s * 0.0977, s * 0.8046, s * 0.8046);
      final rr = ui.RRect.fromRectAndRadius(tile, ui.Radius.circular(tile.width * 0.2237));
      c.drawRRect(rr.shift(ui.Offset(0, s * 0.012)), ui.Paint()..color = const ui.Color(0x59000000)..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, s * 0.012));
      _art(c, src, tile, radius: tile.width * 0.2237);
    }));

    // Tray icon for Windows / Linux: the full-colour tile.
    await _save('assets/tray.png', await _draw(64, (c, s) => _art(c, src, ui.Rect.fromLTWH(0, 0, s, s), radius: s * 0.2237)));

    // macOS menu bar wants a "template" image: black shapes, transparency for the rest.
    // Brightness of the neon artwork becomes the alpha, so the glow turns into the shape.
    final tight = await _draw(88, (c, s) => c.drawImageRect(src, const ui.Rect.fromLTWH(118, 140, 396, 310), ui.Rect.fromLTWH(0, s * 0.12, s, s * 0.76), ui.Paint()..filterQuality = ui.FilterQuality.high));
    final px = (await tight.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    final out = Uint8List(px.lengthInBytes);
    for (var i = 0; i < out.length; i += 4) {
      final v = [px.getUint8(i), px.getUint8(i + 1), px.getUint8(i + 2)].reduce((a, b) => a > b ? a : b);
      final a = ((v - 70) * 255 / 120).clamp(0, 255).round();
      out[i + 3] = a; // r,g,b stay 0 = black
    }
    final comp = await ui.ImmutableBuffer.fromUint8List(out);
    final desc = ui.ImageDescriptor.raw(comp, width: 88, height: 88, pixelFormat: ui.PixelFormat.rgba8888);
    final tray = (await (await desc.instantiateCodec()).getNextFrame()).image;
    await _save('assets/tray_mac.png', tray);
  });
}
