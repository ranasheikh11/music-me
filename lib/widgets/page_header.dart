import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../services/desktop.dart';
import '../services/web_pip.dart';

import '../core/theme/app_theme.dart';
import '../features/settings/settings_page.dart';

class PageHeader extends ConsumerWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.eyebrow});
  final String title;
  final String? subtitle;
  final String? eyebrow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tt = Theme.of(context).textTheme;
    final muted = context.tokens.muted;
    Widget action(String tip, IconData icon, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.only(left: 6),
          child: IconButton(
            tooltip: tip,
            onPressed: onTap,
            icon: Icon(icon, size: 20),
            style: IconButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              backgroundColor: context.tokens.card,
              side: BorderSide(color: context.tokens.cardBorder),
              fixedSize: const Size(40, 40),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 22, 0, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(eyebrow!.toUpperCase(), style: TextStyle(fontSize: 11.5, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: muted))),
                Text(title, style: tt.headlineMedium?.copyWith(fontSize: 32, fontWeight: FontWeight.w800, letterSpacing: -1.0, height: 1.1)),
                if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(subtitle!, style: TextStyle(color: muted, fontSize: 14.5))),
              ],
            ),
          ),
          if (isDesktop) action('Mini player (I)', Icons.picture_in_picture_alt_rounded, () => ref.read(desktopProvider.notifier).enterMini()),
          if (webPipSupported) action('Floating mini player', Icons.picture_in_picture_alt_rounded, () => ref.read(webPipProvider).open()),
          action('Settings', Icons.tune_rounded, () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()))),
        ],
      ),
    );
  }
}

/// Centers page content and caps its width on large screens.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    final pad = w < 700 ? 16.0 : 28.0;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1000), child: Padding(padding: EdgeInsets.symmetric(horizontal: pad), child: child)),
    );
  }
}
