import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../data/providers/backend_provider.dart';
import '../../services/files.dart';
import '../../services/ytdlp.dart';
import '../../state/library_controller.dart';
import '../../state/providers.dart';
import '../../state/sync.dart';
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
                      if (YtDlp.supported) ...[
                        const SectionHeader('Music engine', subtitle: 'Songs are found and played on this device, so nothing gets blocked'),
                        const _EngineCard(),
                      ],
                      const SectionHeader('Your server', subtitle: 'Optional \u2014 for Spotify import and syncing your library between devices'),
                      const _BackendField(),
                      const SizedBox(height: 12),
                      const _SyncCard(),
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
      TextField(controller: _c, keyboardType: TextInputType.url, onSubmitted: (_) => _save(), decoration: const InputDecoration(hintText: 'https://music-me.187-77-178-124.sslip.io', prefixIcon: Icon(Icons.dns_rounded))),
      const SizedBox(height: 10),
      Row(children: [
        FilledButton(onPressed: _busy ? null : _save, child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save & test')),
        const SizedBox(width: 12),
        if (_status != null) Flexible(child: Text(_status!, style: TextStyle(color: context.tokens.muted))),
      ]),
    ]);
  }
}


/// Shows whether yt-dlp (the part that finds the audio) is ready on this computer.
class _EngineCard extends StatelessWidget {
  const _EngineCard();

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: ValueListenableBuilder<String>(
        valueListenable: YtDlp.instance.status,
        builder: (context, status, _) {
          final ok = status.startsWith('Ready');
          final bad = status.startsWith('Problem');
          return Row(
            children: [
              Icon(ok ? Icons.check_circle_rounded : (bad ? Icons.error_outline_rounded : Icons.downloading_rounded), color: bad ? Theme.of(context).colorScheme.error : Theme.of(context).colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(child: Text(status, style: const TextStyle(fontWeight: FontWeight.w600))),
              TextButton(
                onPressed: () async {
                  try {
                    await YtDlp.instance.update();
                    if (context.mounted) toast(context, 'Music engine updated');
                  } catch (_) {}
                },
                child: Text(bad ? 'Try again' : 'Update now'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SyncCard extends ConsumerStatefulWidget {
  const _SyncCard();
  @override
  ConsumerState<_SyncCard> createState() => _SyncCardState();
}

class _SyncCardState extends ConsumerState<_SyncCard> {
  bool _show = false;

  Future<void> _enterCode() async {
    final c = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Use an existing sync code'),
        content: TextField(controller: c, autofocus: true, decoration: const InputDecoration(hintText: 'Paste the code from your other device')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Connect')),
        ],
      ),
    );
    if (code != null && code.length >= 16) {
      await ref.read(syncProvider.notifier).enable(code);
    } else if (code != null && code.isNotEmpty && mounted) {
      toast(context, 'That code looks too short.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(syncProvider);
    final c = ref.read(syncProvider.notifier);
    final muted = context.tokens.muted;
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(s.on ? Icons.cloud_done_rounded : Icons.cloud_off_rounded, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(child: Text(s.on ? 'Sync is on' : 'Sync is off', style: const TextStyle(fontWeight: FontWeight.w800))),
            if (s.busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          ]),
          const SizedBox(height: 6),
          Text(
            s.on ? s.status : 'Keeps your recents, playlists and favourites safe on your server and the same on every device. Songs themselves are never uploaded.',
            style: TextStyle(color: muted, height: 1.4),
          ),
          const SizedBox(height: 12),
          if (!s.on)
            Wrap(spacing: 10, runSpacing: 10, children: [
              FilledButton.icon(onPressed: () => c.enable(SyncController.newCode()), icon: const Icon(Icons.cloud_upload_rounded), label: const Text('Turn on sync')),
              OutlinedButton(onPressed: _enterCode, child: const Text('I have a code')),
            ])
          else ...[
            Row(children: [
              Expanded(child: SelectableText(_show ? s.code! : '\u2022' * 24, style: const TextStyle(fontFamily: 'Menlo', fontSize: 13, letterSpacing: 0.5))),
              IconButton(tooltip: _show ? 'Hide code' : 'Show code', onPressed: () => setState(() => _show = !_show), icon: Icon(_show ? Icons.visibility_off_rounded : Icons.visibility_rounded)),
              IconButton(
                tooltip: 'Copy code',
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: s.code!));
                  if (context.mounted) toast(context, 'Sync code copied. Keep it private: it opens your library.');
                },
                icon: const Icon(Icons.copy_rounded),
              ),
            ]),
            const SizedBox(height: 4),
            Wrap(spacing: 10, runSpacing: 10, children: [
              OutlinedButton.icon(onPressed: s.busy ? null : c.syncNow, icon: const Icon(Icons.sync_rounded), label: const Text('Sync now')),
              TextButton(onPressed: c.disable, child: const Text('Turn off')),
            ]),
          ],
        ],
      ),
    );
  }
}
