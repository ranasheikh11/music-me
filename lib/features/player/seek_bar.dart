import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/format.dart';
import '../../state/player_controller.dart';

class SeekBar extends ConsumerStatefulWidget {
  const SeekBar({super.key});
  @override
  ConsumerState<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends ConsumerState<SeekBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final duration = ref.watch(playerProvider.select((s) => s.duration));
    final pos = ref.watch(positionProvider).value ?? Duration.zero;
    final buffered = ref.watch(bufferedProvider).value ?? Duration.zero;
    final maxMs = duration.inMilliseconds.toDouble();
    final enabled = maxMs > 0;
    final value = (_drag ?? pos.inMilliseconds.toDouble()).clamp(0, enabled ? maxMs : 1).toDouble();
    final muted = context.tokens.muted;

    return Column(
      children: [
        Slider(
          value: enabled ? value : 0,
          secondaryTrackValue: enabled ? buffered.inMilliseconds.toDouble().clamp(value, maxMs).toDouble() : null,
          max: enabled ? maxMs : 1,
          secondaryActiveColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.35),
          onChanged: enabled ? (v) => setState(() => _drag = v) : null,
          onChangeEnd: (v) {
            ref.read(playerProvider.notifier).seek(Duration(milliseconds: v.round()));
            setState(() => _drag = null);
          },
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(formatDuration(Duration(milliseconds: value.round())), style: TextStyle(fontSize: 12, color: muted, fontFeatures: const [FontFeature.tabularFigures()])),
              Text(enabled ? formatDuration(duration) : '--:--', style: TextStyle(fontSize: 12, color: muted, fontFeatures: const [FontFeature.tabularFigures()])),
            ],
          ),
        ),
      ],
    );
  }
}
