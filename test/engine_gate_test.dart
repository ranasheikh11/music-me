import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_me/core/theme/app_theme.dart';
import 'package:music_me/features/setup/engine_gate.dart';
import 'package:music_me/services/ytdlp.dart';
import 'package:music_me/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SharedPreferences> _prefs([Map<String, Object> v = const {}]) async {
  SharedPreferences.resetStatic();
  SharedPreferences.setMockInitialValues(v);
  return SharedPreferences.getInstance();
}

Widget _app(SharedPreferences p) => ProviderScope(
      overrides: [prefsProvider.overrideWithValue(p)],
      child: MaterialApp(theme: buildTheme(Brightness.light), home: const EngineGate(child: Scaffold(body: Text('the app')))),
    );

void main() {
  final st = YtDlp.instance.state;
  setUp(() => st.value = const EngineState(EngineStage.idle));

  testWidgets('first run: shows progress, then a Ready to play button that is remembered', (t) async {
    final p = await _prefs();
    await t.pumpWidget(_app(p));
    expect(find.text('Getting Music Me ready'), findsOneWidget);
    expect(find.text('Ready to play'), findsNothing);

    st.value = const EngineState(EngineStage.downloading, progress: 0.42);
    await t.pump();
    expect(find.text('42%'), findsOneWidget);

    st.value = const EngineState(EngineStage.ready);
    await t.pump();
    expect(find.text('Ready to play'), findsOneWidget);

    await t.tap(find.text('Ready to play'));
    await t.pump();
    expect(find.text('Ready to play'), findsNothing);
    expect(p.getBool('engine_setup_ack_v1'), isTrue);
  });

  testWidgets('a failed setup explains itself and offers only Try again; the app stays hidden', (t) async {
    final p = await _prefs();
    await t.pumpWidget(_app(p));
    st.value = const EngineState(EngineStage.error, error: 'download failed (503)');
    await t.pump();
    expect(find.text("Couldn't finish setting up"), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Skip for now'), findsNothing);
    expect(find.text('Keep going in the background'), findsNothing);
    expect(p.getBool('engine_setup_ack_v1'), isNull);
  });

  testWidgets('once confirmed it never shows again', (t) async {
    final p = await _prefs({'engine_setup_ack_v1': true});
    await t.pumpWidget(_app(p));
    expect(find.text('Getting Music Me ready'), findsNothing);
    expect(find.text('the app'), findsOneWidget);
  });
}
