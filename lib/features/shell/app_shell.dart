import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/responsive.dart';
import '../../state/library_controller.dart';
import '../../state/nav.dart';
import '../../state/trending.dart';
import '../../state/player_controller.dart';
import '../../widgets/cover_art.dart';
import '../../widgets/sky_background.dart';
import '../home/home_page.dart';
import '../library/library_page.dart';
import '../library/playlist_page.dart';
import '../../services/desktop.dart';
import '../mini_player/mini_player_bar.dart';
import '../mini_player/mini_window.dart';
import '../player/queue_list.dart';
import '../search/search_page.dart';

const _destinations = [
  (icon: Icons.home_outlined, selected: Icons.home_rounded, label: 'Home'),
  (icon: Icons.search_rounded, selected: Icons.search_rounded, label: 'Search'),
  (
    icon: Icons.library_music_outlined,
    selected: Icons.library_music_rounded,
    label: 'Library',
  ),
];

class AppShell extends ConsumerWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mini = ref.watch(desktopProvider);
    if (mini) return const MiniWindow();
    final index = ref.watch(navProvider);
    final nav = ref.read(navProvider.notifier);
    void select(int i) {
      // Tapping Home always gives a fresh Home: new shelves, scrolled to the top.
      if (i == 0) {
        refreshHome(ref);
        final c = ref.read(homeScrollProvider);
        if (c.hasClients) c.animateTo(0, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
      }
      nav.go(i);
    }


    final pages = IndexedStack(
      index: index,
      children: const [HomePage(), SearchPage(), LibraryPage()],
    );

    return Scaffold(
      body: SkyBackground(
        child: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, c) {
              final size = screenSizeOf(c.maxWidth);
              final content = Column(
                children: [
                  Expanded(child: pages),
                  const MiniPlayerBar(),
                ],
              );

              switch (size) {
                case ScreenSize.compact:
                  return Column(
                    children: [
                      Expanded(child: content),
                      NavigationBar(
                        selectedIndex: index,
                        onDestinationSelected: select,
                        destinations: [
                          for (final d in _destinations)
                            NavigationDestination(
                              icon: Icon(d.icon),
                              selectedIcon: Icon(d.selected),
                              label: d.label,
                            ),
                        ],
                      ),
                    ],
                  );
                case ScreenSize.medium:
                  return Row(
                    children: [
                      NavigationRail(
                        selectedIndex: index,
                        onDestinationSelected: select,
                        labelType: NavigationRailLabelType.all,
                        leading: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: _Logo(compact: true),
                        ),
                        destinations: [
                          for (final d in _destinations)
                            NavigationRailDestination(
                              icon: Icon(d.icon),
                              selectedIcon: Icon(d.selected),
                              label: Text(d.label),
                            ),
                        ],
                      ),
                      Expanded(child: content),
                    ],
                  );
                case ScreenSize.expanded:
                  return Row(
                    children: [
                      SizedBox(
                        width: 250,
                        child: _Sidebar(index: index, onSelect: select),
                      ),
                      Expanded(child: content),
                      const _RightPanel(),
                    ],
                  );
              }
            },
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({this.compact = false});
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final mark = DecoratedBox(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(10), border: Border.all(color: context.tokens.cardBorder)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SvgPicture.asset(dark ? 'assets/logo/music_me_logo_dark.svg' : 'assets/logo/music_me_logo_light.svg', width: 36, height: 36),
      ),
    );
    if (compact) return mark;
    return Row(
      children: [
        mark,
        const SizedBox(width: 12),
        Text(
          'Music Me',
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            fontSize: 20,
          ),
        ),
      ],
    );
  }
}

class _Sidebar extends ConsumerWidget {
  const _Sidebar({required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlists = ref.watch(libraryProvider.select((l) => l.playlists));
    final muted = context.tokens.muted;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 24, 10, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(6, 0, 0, 26),
            child: _Logo(),
          ),
          for (var i = 0; i < _destinations.length; i++)
            _NavItem(
              icon: i == index
                  ? _destinations[i].selected
                  : _destinations[i].icon,
              label: _destinations[i].label,
              selected: i == index,
              onTap: () => onSelect(i),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 30, 0, 10),
            child: Text(
              'PLAYLISTS',
              style: TextStyle(
                fontSize: 11,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w700,
                color: muted,
              ),
            ),
          ),
          Expanded(
            child: playlists.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                    child: Text(
                      'Playlists you create will show up here.',
                      style: TextStyle(color: muted, fontSize: 13, height: 1.4),
                    ),
                  )
                : ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      for (final p in playlists)
                        _NavItem(
                          icon: Icons.queue_music_rounded,
                          label: p.name,
                          selected: false,
                          dense: true,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => PlaylistPage(id: p.id),
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.dense = false,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final bool dense;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = widget.selected
        ? cs.primary
        : (_hover ? cs.onSurface : context.tokens.muted);
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          height: widget.dense ? 38 : 44,
          margin: const EdgeInsets.symmetric(vertical: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: widget.selected
                ? cs.primaryContainer.withValues(alpha: 0.85)
                : (_hover
                      ? cs.onSurface.withValues(alpha: 0.05)
                      : Colors.transparent),
            borderRadius: BorderRadius.circular(AppTokens.radiusS),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: widget.dense ? 19 : 22, color: fg),
              const SizedBox(width: 13),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: widget.selected
                        ? FontWeight.w700
                        : FontWeight.w600,
                    fontSize: widget.dense ? 13.5 : 14.5,
                    color: widget.selected ? cs.onPrimaryContainer : fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RightPanel extends ConsumerWidget {
  const _RightPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(playerProvider.select((s) => s.current));
    if (track == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 20, 16, 16),
      child: SizedBox(
        width: 330,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: context.tokens.card,
            borderRadius: BorderRadius.circular(AppTokens.radiusL),
            border: Border.all(color: context.tokens.cardBorder),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    CoverArt(track: track, size: 220, radius: 22, shadow: true),
                    const SizedBox(height: 18),
                    Text(
                      track.displayTitle,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      track.displayArtist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: context.tokens.muted),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'UP NEXT',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700,
                      color: context.tokens.muted,
                    ),
                  ),
                ),
              ),
              const Expanded(child: QueueList()),
            ],
          ),
        ),
      ),
    );
  }
}
