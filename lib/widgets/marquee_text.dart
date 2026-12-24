import 'package:material_ui/material_ui.dart';

/// Text that scrolls back and forth when it doesn't fit.
class MarqueeText extends StatefulWidget {
  const MarqueeText(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;
  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText> {
  final _c = ScrollController();
  bool _running = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loop());
  }

  @override
  void didUpdateWidget(MarqueeText old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text && _c.hasClients) _c.jumpTo(0);
  }

  Future<void> _loop() async {
    if (_running) return;
    _running = true;
    while (mounted) {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (!mounted || !_c.hasClients) break;
      final max = _c.position.maxScrollExtent;
      if (max > 0) {
        await _c.animateTo(max, duration: Duration(milliseconds: (max * 28).round().clamp(600, 12000)), curve: Curves.linear);
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!mounted || !_c.hasClients) break;
        await _c.animateTo(0, duration: const Duration(milliseconds: 500), curve: Curves.easeOut);
      }
    }
    _running = false;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        controller: _c,
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        child: Text(widget.text, maxLines: 1, softWrap: false, style: widget.style),
      );
}
