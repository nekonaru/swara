import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:swara/services/player_service.dart';
import 'package:swara/widgets/sleep_timer_sheet.dart';

// The sleep sheet groups every timer control into clear sections. These
// checks keep the sections present and the layout from overflowing on a
// small phone with a large text scale.
void main() {
  Future<void> pumpSheet(WidgetTester tester,
      {required double width, required double textScale}) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    tester.view.physicalSize = Size(width, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: MediaQuery(
        data: MediaQueryData(
          size: Size(width, 640),
          textScaler: TextScaler.linear(textScale),
        ),
        child: const Scaffold(body: SleepTimerSheet()),
      ),
    ));
    await tester.pump();
  }

  Future<void> tapText(WidgetTester tester, String label,
      {int occurrence = 0}) async {
    final target = find.text(label).at(occurrence);
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pump();
  }

  testWidgets('the sleep sheet keeps its sections at 2x text',
      (tester) async {
    await pumpSheet(tester, width: 320, textScale: 2);

    expect(tester.takeException(), isNull);
    // Quick presets for the common durations.
    expect(find.text('Quick presets'), findsOneWidget);
    for (final label in ['15m', '30m', '45m', '60m']) {
      expect(find.text(label), findsOneWidget);
    }
    // Custom duration uses numeric fields, not wheels.
    expect(find.text('Custom duration'), findsOneWidget);
    expect(find.byKey(const Key('sleep_hours_field')), findsOneWidget);
    expect(find.byKey(const Key('sleep_minutes_field')), findsOneWidget);
    expect(find.byKey(const Key('sleep_seconds_field')), findsOneWidget);
    // The daily schedule section is always available.
    expect(find.text('Daily schedule'), findsOneWidget);

    // Song count mode swaps the fields for the song picker without throwing.
    await tapText(tester, 'Songs');
    expect(tester.takeException(), isNull);
    expect(find.text('Quick presets'), findsNothing);

    // Bedtime mode shows the clock picker.
    await tapText(tester, 'Bedtime');
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.bedtime_outlined), findsOneWidget);

    // Dispose the sheet so its periodic tickers are cancelled.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('quick presets sit in one row of equal widths at 360dp',
      (tester) async {
    await pumpSheet(tester, width: 360, textScale: 1);

    expect(tester.takeException(), isNull);
    final rects = [
      for (final label in ['15m', '30m', '45m', '60m'])
        tester.getRect(find.widgetWithText(OutlinedButton, label)),
    ];
    final top = rects.first.top;
    for (final rect in rects) {
      expect((rect.top - top).abs(), lessThan(1),
          reason: 'every preset tile must share the same row');
      expect(rect.width, closeTo(rects.first.width, 1),
          reason: 'every preset tile must have the same width');
    }
    for (var i = 1; i < rects.length; i++) {
      expect(rects[i].left, greaterThan(rects[i - 1].right));
    }

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('every mode chip is selectable', (tester) async {
    await pumpSheet(tester, width: 360, textScale: 1);

    await tapText(tester, 'Songs');
    expect(tester.takeException(), isNull);
    expect(find.text('Quick presets'), findsNothing);

    await tapText(tester, 'Bedtime');
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.bedtime_outlined), findsOneWidget);

    await tapText(tester, 'Until album ends');
    expect(tester.takeException(), isNull);
    expect(find.text('Until album ends'), findsWidgets);

    await tapText(tester, 'Until playlist ends');
    expect(tester.takeException(), isNull);
    expect(find.text('Until playlist ends'), findsWidgets);

    await tapText(tester, 'Time');
    expect(tester.takeException(), isNull);
    expect(find.text('Quick presets'), findsOneWidget);
    expect(find.byKey(const Key('sleep_hours_field')), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the finish last song switch toggles the service value',
      (tester) async {
    PlayerService.instance.setFinishCurrentSongOnSleep(false);
    addTearDown(() => PlayerService.instance.setFinishCurrentSongOnSleep(false));
    await pumpSheet(tester, width: 360, textScale: 1);

    final tile = find.ancestor(
      of: find.text('Finish the last song'),
      matching: find.byType(SwitchListTile),
    );
    final switchFinder = find.descendant(of: tile, matching: find.byType(Switch));
    expect(switchFinder, findsOneWidget);
    expect(tester.widget<Switch>(switchFinder).value, isFalse);
    expect(PlayerService.instance.finishCurrentSongOnSleep, isFalse);

    await tester.ensureVisible(switchFinder);
    await tester.pump();
    await tester.tap(switchFinder);
    await tester.pump();
    expect(tester.widget<Switch>(switchFinder).value, isTrue);
    expect(PlayerService.instance.finishCurrentSongOnSleep, isTrue);

    await tester.tap(switchFinder);
    await tester.pump();
    expect(tester.widget<Switch>(switchFinder).value, isFalse);
    expect(PlayerService.instance.finishCurrentSongOnSleep, isFalse);

    await tester.pumpWidget(const SizedBox());
  });

  // The steppers must step from the tracked value _start reads, not from
  // the raw text. A cleared field keeps its last valid value (15 minutes
  // by default), so stepping up must show 16, not restart from 0. A typed
  // out of range value is tracked clamped (99 minutes becomes 59), so
  // stepping down must show 58, not clamp the raw 99 back to 59.
  testWidgets('steppers step the tracked value, not the raw text',
      (tester) async {
    await pumpSheet(tester, width: 360, textScale: 1);
    await tester.ensureVisible(find.byKey(const Key('sleep_minutes_field')));
    await tester.pump();

    String fieldText() => tester
        .widget<TextField>(find.byKey(const Key('sleep_minutes_field')))
        .controller!
        .text;

    await tester.enterText(find.byKey(const Key('sleep_minutes_field')), '');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.keyboard_arrow_up).at(1));
    await tester.pump();
    expect(fieldText(), '16',
        reason: 'stepping a cleared field must continue from the last '
            'valid tracked value');

    await tester.enterText(find.byKey(const Key('sleep_minutes_field')), '99');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.keyboard_arrow_down).at(1));
    await tester.pump();
    expect(fieldText(), '58',
        reason: 'stepping after typing 99 must step down from the '
            'clamped tracked value 59');

    await tester.pumpWidget(const SizedBox());
  });

  // The duration steppers are icon only buttons: each needs a spoken
  // label and a full 48dp target, like every other icon button.
  testWidgets('duration steppers have tooltips and 48dp targets',
      (tester) async {
    await pumpSheet(tester, width: 320, textScale: 2.0);
    await tester.ensureVisible(find.byKey(const Key('sleep_minutes_field')));
    await tester.pump();

    for (final unit in ['h', 'm', 's']) {
      expect(find.byTooltip('Increase $unit'), findsOneWidget, reason: unit);
      expect(find.byTooltip('Decrease $unit'), findsOneWidget, reason: unit);
    }
    for (final icon in [Icons.keyboard_arrow_up, Icons.keyboard_arrow_down]) {
      expect(find.byIcon(icon), findsNWidgets(3));
      for (var i = 0; i < 3; i++) {
        final button = find.ancestor(
            of: find.byIcon(icon).at(i), matching: find.byType(IconButton));
        final size = tester.getSize(button);
        expect(size.width, greaterThanOrEqualTo(48),
            reason: 'stepper $icon at $i is ${size.width} wide');
        expect(size.height, greaterThanOrEqualTo(48),
            reason: 'stepper $icon at $i is ${size.height} high');
      }
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('typed h/m/s fields start the same duration the wheels did',
      (tester) async {
    await pumpSheet(tester, width: 360, textScale: 1);

    await tester.ensureVisible(find.byKey(const Key('sleep_hours_field')));
    await tester.pump();
    await tester.enterText(
        find.byKey(const Key('sleep_hours_field')), '1');
    await tester.enterText(
        find.byKey(const Key('sleep_minutes_field')), '5');
    await tester.enterText(
        find.byKey(const Key('sleep_seconds_field')), '30');
    await tester.pump();

    await tapText(tester, 'Start');
    await tester.pumpWidget(const SizedBox());
    await tester.pump();

    final remaining = PlayerService.instance.sleepTimerRemaining;
    expect(remaining, isNotNull);
    // 1h 5m 30s, minus the moments the fake clock advanced while tapping.
    expect(remaining!.inSeconds, inInclusiveRange(3910, 3930),
        reason: 'fields must yield the same duration as the old wheels');
    // Cancel inside the body: the binding verifies pending timers before
    // addTearDown callbacks run.
    PlayerService.instance.cancelSleepTimer();
  });
}
