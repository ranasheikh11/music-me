import 'dart:ui';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:music_me/app.dart';
import 'package:music_me/state/providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('app boots with greeting and navigation', (tester) async {
    SharedPreferences.setMockInitialValues({'engine_setup_ack_v1': true});
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(overrides: [prefsProvider.overrideWithValue(prefs)], child: const MusicMeApp()));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.textContaining('Good '), findsWidgets);
    expect(find.text('Search'), findsWidgets);
    await tester.tap(find.text('Library').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Start your first playlist'), findsOneWidget);
  });
}
