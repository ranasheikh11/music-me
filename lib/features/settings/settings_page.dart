import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/providers/backend_provider.dart';
import '../../services/files.dart';
import '../../state/library_controller.dart';
import '../../state/providers.dart';
import '../../widgets/common.dart';
import '../../widgets/page_header.dart';
import '../../widgets/sky_background.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeModeProvider);
    const keys = {
      'Space': 'Play / pause',
      '← →': 'Seek 5 seconds',
      '↑ ↓': 'Volume',
      'N / P': 'Next / previous',
      'S': 'Shuffle',
      'R': 'Repeat',
      'M': 'Mute',
      'L': 'Like current song',
      'I': 'Mini player (desktop)',
      'F': 'Full screen (desktop)',
      'Z': 'Maximize / restore (desktop)',
      'H': 'Minimize (desktop)',
      'Esc': 'Leave full screen',
    };
    return Scaffold(
      body: SkyBackground(
        child: SafeArea(
          child: Column(
            children: [
              Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.all(4), child: BackButton())),
              Expanded(
                child: PageBody(
                  child: ListView(
                    children: [
                      Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Settings', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -0.8))),
                      const SectionHeader('Appearance'),
                      SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: ThemeMode.system, label: Text('Auto'), icon: Icon(Icons.brightness_auto_rounded)),
                          ButtonSegment(value: ThemeMode.light, label: Text('Day'), icon: Icon(Icons.wb_sunny_rounded)),
                          ButtonSegment(value: ThemeMode.dark, label: Text('Night'), icon: Icon(Icons.nightlight_round)),
                        ],
                        selected: {mode},
                        onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
                      ),
                      const SectionHeader('Resolver backend', subtitle: 'Optional — enables Spotify import and web search'),
                      const _BackendField(),
                      const SectionHeader('Backup'),
                      Wrap(spacing: 10, runSpacing: 10, children: [
                        OutlinedButton.icon(
                          icon: const Icon(Icons.upload_rounded),
                          label: const Text('Export playlists'),
                          onPressed: () async {
                            final ok = await saveBackup(ref.read(libraryProvider.notifier).exportJson());
                            if (context.mounted && ok) toast(context, 'Backup saved');
                          },
                        ),
                        OutlinedButton.icon(
                          icon: const Icon(Icons.download_rounded),
                          label: const Text('Import backup'),
                          onPressed: () async {
                            try {
                              final src = await pickBackup();
                              if (src == null) return;
                              final n = ref.read(libraryProvider.notifier).importJson(src);
                              if (context.mounted) toast(context, 'Imported $n new playlist${n == 1 ? '' : 's'}');
                            } catch (_) {
                              if (context.mounted) toast(context, "That doesn't look like a Music Me backup.");
                            }
                          },
                        ),
                      ]),
                      const SectionHeader('Keyboard shortcuts'),
                      GlassCard(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(children: [
                          for (final e in keys.entries)
                            ListTile(
                              dense: true,
                              title: Text(e.value),
                              trailing: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(color: Theme.of(context).colorScheme.primaryContainer, borderRadius: BorderRadius.circular(8)),
                                child: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                              ),
                            ),
                        ]),
                      ),
                      const SectionHeader('About'),
                      GlassCard(
                        padding: const EdgeInsets.all(18),
                        child: Text(
                          'Music Me streams audio only — never video. Demo songs are royalty-free (SoundHelix). On desktop, search and playlist import use YouTube audio streams for personal use; please respect the sources\' terms.',
                          style: TextStyle(color: context.tokens.muted, height: 1.5),
                        ),
                      ),
                      const SizedBox(height: 32),
                    ],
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

class _BackendField extends ConsumerStatefulWidget {
  const _BackendField();
  @override
  ConsumerState<_BackendField> createState() => _BackendFieldState();
}

class _BackendFieldState extends ConsumerState<_BackendField> {
  late final _c = TextEditingController(text: ref.read(backendUrlProvider));
  String? _status;
  bool _busy = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    ref.read(backendUrlProvider.notifier).set(_c.text);
    if (_c.text.trim().isEmpty) {
      setState(() => _status = 'Backend disabled.');
      return;
    }
    setState(() { _busy = true; _status = null; });
    final ok = await BackendProvider(_c.text).healthy();
    if (mounted) setState(() { _busy = false; _status = ok ? 'Connected ✓' : "Saved, but I can't reach it yet. Is it running?"; });
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      TextField(controller: _c, keyboardType: TextInputType.url, onSubmitted: (_) => _save(), decoration: const InputDecoration(hintText: 'http://localhost:8787', prefixIcon: Icon(Icons.dns_rounded))),
      const SizedBox(height: 10),
      Row(children: [
        FilledButton(onPressed: _busy ? null : _save, child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save & test')),
        const SizedBox(width: 12),
        if (_status != null) Flexible(child: Text(_status!, style: TextStyle(color: context.tokens.muted))),
      ]),
    ]);
  }
}
