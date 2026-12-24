import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers/audio_provider.dart' show friendlyEngineError;
import '../../services/ytdlp.dart';
import '../../core/theme/app_theme.dart';
import '../../state/providers.dart';
import '../../widgets/sky_background.dart';

const _ackKey = 'engine_setup_ack_v1';

/// First-run screen: shows the music engine being set up, then a
/// "Ready to play" button. After it has been confirmed once it never shows again.
class EngineGate extends ConsumerStatefulWidget {
  const EngineGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<EngineGate> createState() => _EngineGateState();
}

class _EngineGateState extends ConsumerState<EngineGate> {
  late bool _show;

  @override
  void initState() {
    super.initState();
    _show =
        YtDlp.supported && !(ref.read(prefsProvider).getBool(_ackKey) ?? false);
  }

  void _done() {
    ref.read(prefsProvider).setBool(_ackKey, true);
    setState(() => _show = false);
  }

  void _retry() {
    YtDlp.instance.ensure().then((_) {}, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return widget.child;
    return Stack(
      children: [
        widget.child,
        // Covers the whole window: nothing of the app is visible or clickable until it is ready.
        Positioned.fill(
          child: Material(
            type: MaterialType.canvas,
            child: SkyBackground(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 460),
                    child: ValueListenableBuilder<EngineState>(
                      valueListenable: YtDlp.instance.state,
                      builder: (context, s, _) =>
                          _Dialog(state: s, onReady: _done, onRetry: _retry),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Dialog extends StatelessWidget {
  const _Dialog({
    required this.state,
    required this.onReady,
    required this.onRetry,
  });
  final EngineState state;
  final VoidCallback onReady, onRetry;

  static const _steps = [
    'Download the music engine',
    'Check it is safe',
    'Unpack it',
    'Get it ready',
  ];

  int get _active => switch (state.stage) {
    EngineStage.idle || EngineStage.checking || EngineStage.downloading => 0,
    EngineStage.verifying => 1,
    EngineStage.unpacking => 2,
    EngineStage.warming => 3,
    EngineStage.ready => 4,
    EngineStage.error => -1,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final ready = state.stage == EngineStage.ready;
    final error = state.stage == EngineStage.error;
    final dl = state.stage == EngineStage.downloading;
    final title = ready
        ? "You're all set"
        : (error ? "Couldn't finish setting up" : 'Getting Music Me ready');
    final sub = ready
        ? 'Everything is ready. Songs play straight from your computer.'
        : error
        ? friendlyEngineError(state.error ?? 'unknown problem')
        : 'This happens once, the first time you open the app. It can take a minute.';

    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(32, 34, 32, 28),
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: t.cardBorder),
        boxShadow: [
          BoxShadow(
            color: t.shadow.withValues(alpha: .22),
            blurRadius: 60,
            offset: const Offset(0, 24),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: cs.primary.withValues(alpha: .35),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.asset(
                'assets/icons/app_icon.png',
                width: 88,
                height: 88,
                cacheWidth: 264,
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            sub,
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.45),
          ),
          const SizedBox(height: 26),
          if (!error) ...[
            for (var i = 0; i < _steps.length; i++)
              _StepRow(
                label: _steps[i],
                done: _active > i,
                active: _active == i,
                detail: i == 0 && dl && state.progress != null
                    ? '${(state.progress! * 100).round()}%'
                    : null,
              ),
            const SizedBox(height: 18),
            if (!ready)
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  value: dl ? state.progress : null,
                ),
              ),
            if (ready) ...[
              const SizedBox(height: 6),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                onPressed: onReady,
                icon: const Icon(Icons.play_arrow_rounded),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  child: Text(
                    'Ready to play',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ],
          if (error) ...[
            FilledButton(
              onPressed: onRetry,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 8, horizontal: 14),
                child: Text(
                  'Try again',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.label,
    required this.done,
    required this.active,
    this.detail,
  });
  final String label;
  final bool done, active;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = done || active
        ? cs.onSurface
        : cs.onSurfaceVariant.withValues(alpha: .6);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: done
                ? Icon(Icons.check_circle_rounded, color: cs.primary, size: 22)
                : active
                ? const Padding(
                    padding: EdgeInsets.all(3),
                    child: CircularProgressIndicator(strokeWidth: 2.4),
                  )
                : Icon(Icons.circle_outlined, color: color, size: 20),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          if (detail != null)
            Text(
              detail!,
              style: TextStyle(color: cs.primary, fontWeight: FontWeight.w700),
            ),
        ],
      ),
    );
  }
}
