import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/lyrics.dart';
import '../../state/player_controller.dart';
import '../../widgets/common.dart';

class LyricsView extends ConsumerStatefulWidget {
  const LyricsView({super.key});
  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView> {
  int _active = -1;
  List<GlobalKey> _keys = [];

  @override
  Widget build(BuildContext context) {
    final track = ref.watch(playerProvider.select((s) => s.current));
    if (track == null) return const SizedBox.shrink();
    final async = ref.watch(lyricsProvider(track));
    final cs = Theme.of(context).colorScheme;

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, _) => const SizedBox.shrink(),
      data: (l) {
        if (l.isEmpty) {
          return const EmptyState(icon: Icons.lyrics_outlined, title: 'No lyrics found', message: 'Instrumentals and very new songs might not have any yet.');
        }
        if (l.synced.isEmpty) {
          return SingleChildScrollView(padding: const EdgeInsets.all(24), child: Text(l.plain!, style: const TextStyle(fontSize: 17, height: 1.7)));
        }
        if (_keys.length != l.synced.length) _keys = List.generate(l.synced.length, (_) => GlobalKey());
        ref.listen(positionProvider, (_, pos) {
          final p = pos.value ?? Duration.zero;
          var idx = -1;
          for (var i = 0; i < l.synced.length; i++) {
            if (l.synced[i].time <= p) {
              idx = i;
            } else {
              break;
            }
          }
          if (idx != _active) {
            setState(() => _active = idx);
            final ctx = idx >= 0 && idx < _keys.length ? _keys[idx].currentContext : null;
            if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0.4, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic);
          }
        });
        return ListView.builder(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 80),
          itemCount: l.synced.length,
          itemBuilder: (_, i) {
            final line = l.synced[i];
            final on = i == _active;
            return InkWell(
              key: _keys[i],
              borderRadius: BorderRadius.circular(12),
              onTap: () => ref.read(playerProvider.notifier).seek(line.time),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 300),
                  style: TextStyle(
                    fontSize: on ? 24 : 19,
                    fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                    color: on ? cs.primary : context.tokens.muted.withValues(alpha: 0.75),
                    height: 1.3,
                  ),
                  child: Text(line.text.isEmpty ? '♪' : line.text),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

Future<void> showLyricsSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        maxChildSize: 0.95,
        builder: (ctx, _) => Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(24, 0, 24, 8), child: Align(alignment: Alignment.centerLeft, child: Text('Lyrics', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)))),
          const Expanded(child: LyricsView()),
        ]),
      ),
    );
