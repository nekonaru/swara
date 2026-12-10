import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:swara/widgets/sleep_timer_sheet.dart';

// The sleep sheet groups every timer control into clear sections. These
// checks keep the sections present and the layout from overflowing on a
// small phone with a large text scale.
void main() {
  testWidgets('the sleep sheet keeps its sections at 2x text',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(const MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2),
        ),
        child: Scaffold(body: SleepTimerSheet()),
      ),
    ));
    await tester.pump();

    expect(tester.takeException(), isNull);
    // Quick presets for the common durations.
    expect(find.text('Quick presets'), findsOneWidget);
    for (final label in ['15m', '30m', '45m', '60m']) {
      expect(find.text(label), findsOneWidget);
    }
    // Custom duration keeps the wheel.
    expect(find.text('Custom duration'), findsOneWidget);
    // The daily schedule section is always available.
    expect(find.text('Daily schedule'), findsOneWidget);

    Future<void> tapMode(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await tester.pump();
    }

    // Song count mode swaps the wheel for the song picker without throwing.
    await tapMode('Songs');
    expect(tester.takeException(), isNull);
    expect(find.text('Quick presets'), findsNothing);

    // Bedtime mode shows the clock picker.
    await tapMode('Bedtime');
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.bedtime_outlined), findsOneWidget);

    // Dispose the sheet so its periodic tickers are cancelled.
    await tester.pumpWidget(const SizedBox());
  });
}
