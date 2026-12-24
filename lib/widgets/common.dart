import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import '../data/models/track.dart';
import '../state/library_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 34, 2, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: tt.titleLarge?.copyWith(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.5, height: 1.15)),
                if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 3), child: Text(subtitle!, style: tt.bodySmall?.copyWith(fontSize: 13, color: context.tokens.muted))),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, required this.message, this.action});
  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(shape: BoxShape.circle, color: cs.primaryContainer),
                child: Icon(icon, size: 38, color: cs.primary),
              ),
              const SizedBox(height: 18),
              Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800), textAlign: TextAlign.center),
              const SizedBox(height: 6),
              Text(message, style: TextStyle(color: context.tokens.muted, height: 1.4), textAlign: TextAlign.center),
              if (action != null) ...[const SizedBox(height: 18), action!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Frosted surface used for cards and the mini player.
class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding, this.radius = AppTokens.radiusM, this.onTap});
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        color: t.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: t.cardBorder),
        boxShadow: [BoxShadow(color: t.shadow.withValues(alpha: 0.12), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: Padding(padding: padding ?? EdgeInsets.zero, child: child)),
      ),
    );
  }
}

void toast(BuildContext context, String message) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 3)));
}

Future<String?> askName(BuildContext context, {String title = 'New playlist', String initial = '', String action = 'Create'}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTokens.radiusL)),
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: const InputDecoration(hintText: 'Give it a name you\'ll love'),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: Text(action)),
      ],
    ),
  );
}

Future<void> showAddToPlaylist(BuildContext context, WidgetRef ref, Track track) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Consumer(
      builder: (ctx, ref, _) {
        final lists = ref.watch(libraryProvider).playlists;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.7, maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: Align(alignment: Alignment.centerLeft, child: Text('Add to playlist', style: Theme.of(ctx).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
                ),
                ListTile(
                  leading: CircleAvatar(backgroundColor: Theme.of(ctx).colorScheme.primaryContainer, child: const Icon(Icons.add_rounded)),
                  title: const Text('New playlist'),
                  onTap: () async {
                    final name = await askName(ctx);
                    if (name == null) return;
                    final id = ref.read(libraryProvider.notifier).createPlaylist(name);
                    ref.read(libraryProvider.notifier).addToPlaylist(id, track);
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                      toast(context, 'Added to "${name.trim().isEmpty ? 'Untitled playlist' : name.trim()}"');
                    }
                  },
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final p in lists)
                        ListTile(
                          leading: const CircleAvatar(child: Icon(Icons.queue_music_rounded)),
                          title: Text(p.name),
                          subtitle: Text('${p.tracks.length} songs'),
                          onTap: () {
                            final added = ref.read(libraryProvider.notifier).addToPlaylist(p.id, track);
                            Navigator.pop(ctx);
                            toast(context, added ? 'Added to "${p.name}"' : 'Already in "${p.name}"');
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}
