// Renders the Music Me logo (same geometry as assets/logo/*.svg) into the PNGs
// the platform icon tools need. Run:  flutter test tool/make_icons_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

const _bg = ui.Color(0xFF0B1220);
const _bg2 = ui.Color(0xFF10203A);
const _ring = ui.Color(0xFF38BDF8);
const _stroke = ui.Color(0xFF38BDF8);
const _dot = ui.Color(0xFF7DD3FC);

ui.Path _mark() => ui.Path()
  ..moveTo(150, 302)
  ..lineTo(150, 220)
  ..cubicTo(150, 190, 184, 176, 204, 200)
  ..lineTo(246, 254)
  ..cubicTo(251, 261, 261, 261, 266, 254)
  ..lineTo(308, 200)
  ..cubicTo(328, 176, 362, 190, 362, 220)
  ..lineTo(362, 302);

/// Draws the logo into a [size] box at (dx, dy), scaled by [zoom] around its centre.
void _logo(ui.Canvas c, double size, {double dx = 0, double dy = 0, double zoom = 1, bool ring = true, ui.Color? mono, ui.Color? strokeColor, ui.Color? ringColor, ui.Color? dotColor, double ringAlpha = 0.45}) {
  c.save();
  c.translate(dx + size / 2, dy + size / 2);
  c.scale(size / 512 * zoom);
  c.translate(-256, -256);
  if (ring) {
    c.drawCircle(const ui.Offset(256, 256), 168, ui.Paint()..style = ui.PaintingStyle.stroke..strokeWidth = 10..color = (mono ?? ringColor ?? _ring).withValues(alpha: mono != null ? 1 : ringAlpha));
  }
  c.drawPath(
    _mark(),
    ui.Paint()
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 30
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round
      ..color = mono ?? strokeColor ?? _stroke,
  );
  c.drawCircle(const ui.Offset(256, 156), 16, ui.Paint()..color = mono ?? dotColor ?? _dot);
  c.restore();
}

Future<void> _png(String path, int px, void Function(ui.Canvas, double) draw) async {
  final rec = ui.PictureRecorder();
  final c = ui.Canvas(rec);
  draw(c, px.toDouble());
  final img = await rec.endRecording().toImage(px, px);
  final data = (await img.toByteData(format: ui.ImageByteFormat.png))!;
  File(path).writeAsBytesSync(data.buffer.asUint8List());
  stdout.writeln('wrote $path ($px px)');
}

ui.Paint _tile(double s) => ui.Paint()..shader = ui.Gradient.linear(ui.Offset.zero, ui.Offset(0, s), [_bg2, _bg]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('render icons', () async {
    // Full-bleed square: web (maskable-safe), Windows base.
    await _png('assets/icons/app_icon.png', 1024, (c, s) {
      c.drawRect(ui.Rect.fromLTWH(0, 0, s, s), _tile(s));
      _logo(c, s, zoom: 1.08);
    });

    // Rounded full-bleed: Windows / Linux.
    await _png('assets/icons/app_icon_round.png', 1024, (c, s) {
      c.drawRRect(ui.RRect.fromRectAndRadius(ui.Rect.fromLTWH(0, 0, s, s), ui.Radius.circular(s * 0.2237)), _tile(s));
      _logo(c, s, zoom: 1.08);
    });

    // macOS: Apple's 824/1024 squircle-ish tile with margin and a soft shadow.
    await _png('assets/icons/app_icon_mac.png', 1024, (c, s) {
      final tile = ui.Rect.fromLTWH(s * 0.0977, s * 0.0977, s * 0.8046, s * 0.8046);
      final rr = ui.RRect.fromRectAndRadius(tile, ui.Radius.circular(tile.width * 0.2237));
      c.drawRRect(rr.shift(ui.Offset(0, s * 0.012)), ui.Paint()..color = const ui.Color(0x59000000)..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, s * 0.012));
      c.drawRRect(rr, _tile(s)..shader = ui.Gradient.linear(tile.topCenter, tile.bottomCenter, [_bg2, _bg]));
      _logo(c, tile.width, dx: tile.left, dy: tile.top, zoom: 1.08);
    });

    // Menu-bar icon (macOS template image: alpha only, no ring).
    await _png('assets/tray_mac.png', 44, (c, s) => _logo(c, s, ring: false, mono: const ui.Color(0xFF000000), zoom: 1.7));
    // Tray icon for Windows / Linux.
    await _png('assets/tray.png', 64, (c, s) => _logo(c, s, ring: false, strokeColor: const ui.Color(0xFF0EA5E9), dotColor: const ui.Color(0xFF38BDF8), zoom: 1.7));
  });
}
