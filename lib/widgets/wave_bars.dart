import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Equalizer-style wave. Animates while [active]; eases to a soft idle pulse when paused.
class WaveBars extends StatefulWidget {
  const WaveBars({super.key, required this.active, this.bars = 5, this.height = 22, this.width = 26, this.color});

  final bool active;
  final int bars;
  final double height;
  final double width;
  final Color? color;

  @override
  State<WaveBars> createState() => _WaveBarsState();
}

class _WaveBarsState extends State<WaveBars> with TickerProviderStateMixin {
  late final AnimationController _t = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
  late final AnimationController _amp = AnimationController(vsync: this, duration: const Duration(milliseconds: 450), value: widget.active ? 1 : 0);

  @override
  void didUpdateWidget(WaveBars old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _amp.animateTo(widget.active ? 1 : 0, curve: Curves.easeInOut);
  }

  @override
  void dispose() {
    _t.dispose();
    _amp.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(widget.width, widget.height),
        painter: _WavePainter(_t, _amp, widget.bars, color),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.t, this.amp, this.bars, this.color) : super(repaint: Listenable.merge([t, amp]));

  final Animation<double> t;
  final Animation<double> amp;
  final int bars;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final gap = size.width / (bars * 2 - 1);
    final paint = Paint()
      ..color = color
      ..strokeCap = StrokeCap.round
      ..strokeWidth = gap;
    final minH = gap;
    for (var i = 0; i < bars; i++) {
      final phase = i * 1.3;
      final speed = 1 + (i % 3) * 0.5;
      final wave = 0.5 + 0.5 * math.sin(2 * math.pi * t.value * speed + phase);
      final idle = 0.18 + 0.1 * math.sin(2 * math.pi * t.value + phase);
      final level = idle * (1 - amp.value) + (0.2 + 0.8 * wave) * amp.value;
      final h = minH + (size.height - minH) * level;
      final x = gap / 2 + i * gap * 2;
      canvas.drawLine(Offset(x, (size.height - h) / 2), Offset(x, (size.height + h) / 2), paint);
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.color != color || old.bars != bars;
}
