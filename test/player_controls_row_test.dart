import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:swara/screens/player_screen.dart';
import 'package:swara/services/player_service.dart';

// Guard for the player secondary row: shuffle, repeat, favorite, sleep
// timer and queue must sit on one horizontal line. They used to be wide
// labelled controls inside a Wrap, which broke onto several lines and
// looked stacked vertically on a normal phone width.
void main() {
  Future<List<String>> pumpControls(
    WidgetTester tester, {
    required double width,
    required double textScale,
    required List<String> taps,
    bool sleepActive = false,
  }) async {
    tester.view.physicalSize = Size(width, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 640),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: PlayerSecondaryControls(
                isShuffle: true,
                repeatMode: SwaraRepeatMode.all,
                isFavorite: false,
                sleepActive: sleepActive,
                shuffleLabel: 'Shuffle',
                repeatLabel: 'Repeat all',
                favoriteLabel: 'Favorite',
                sleepLabel: 'Sleep timer',
                queueLabel: 'Queue',
                onShuffle: () => taps.add('shuffle'),
                onRepeat: () => taps.add('repeat'),
                onFavorite: () => taps.add('favorite'),
                onSleepTimer: () => taps.add('sleep'),
                onQueue: () => taps.add('queue'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    return taps;
  }

  List<Offset> iconButtonCenters(WidgetTester tester) {
    final buttons = find.byType(IconButton);
    expect(buttons, findsNWidgets(5));
    return [
      for (var i = 0; i < 5; i++) tester.getCenter(buttons.at(i)),
    ];
  }

  testWidgets('secondary controls share one horizontal line at phone width',
      (tester) async {
    final taps = <String>[];
    await pumpControls(tester, width: 360, textScale: 1.0, taps: taps);

    expect(tester.takeException(), isNull);
    final centers = iconButtonCenters(tester);
    final top = centers.first.dy;
    for (final center in centers) {
      expect((center.dy - top).abs(), lessThan(2.0),
          reason: 'every secondary control must sit on the same line');
    }
    for (var i = 1; i < centers.length; i++) {
      expect(centers[i].dx, greaterThan(centers[i - 1].dx),
          reason: 'controls run left to right in one row');
    }
    for (final tooltip in [
      'Shuffle',
      'Repeat all',
      'Favorite',
      'Sleep timer',
      'Queue',
    ]) {
      expect(find.byTooltip(tooltip), findsOneWidget, reason: tooltip);
    }
  });

  testWidgets('secondary controls stay on one line at 2x text scale',
      (tester) async {
    final taps = <String>[];
    await pumpControls(tester, width: 320, textScale: 2.0, taps: taps);

    expect(tester.takeException(), isNull);
    final centers = iconButtonCenters(tester);
    final top = centers.first.dy;
    for (final center in centers) {
      expect((center.dy - top).abs(), lessThan(2.0),
          reason: 'controls must not wrap at 2x text scale');
    }
  });

  testWidgets('each secondary control keeps its own callback', (tester) async {
    final taps = <String>[];
    await pumpControls(tester, width: 360, textScale: 1.0, taps: taps);

    final buttons = find.byType(IconButton);
    for (var i = 0; i < 5; i++) {
      await tester.tap(buttons.at(i));
      await tester.pump();
    }
    expect(taps, ['shuffle', 'repeat', 'favorite', 'sleep', 'queue']);
  });

  // The badge path was never pumped: every case above used sleepActive
  // false, so the countdown label inside the Badge never entered the tree.
  // With a real song-count timer running, the badge must keep all five
  // buttons on one line at 2x text and must not paint over the queue
  // button (its neighbour on the right).
  testWidgets('sleep badge keeps one line and clears the queue at 2x',
      (tester) async {
    final taps = <String>[];
    PlayerService.instance.setSleepTimerBySongs(12);
    addTearDown(() => PlayerService.instance.cancelSleepTimer());
    await pumpControls(tester,
        width: 320, textScale: 2.0, taps: taps, sleepActive: true);

    expect(tester.takeException(), isNull);
    final centers = iconButtonCenters(tester);
    final top = centers.first.dy;
    for (final center in centers) {
      expect((center.dy - top).abs(), lessThan(2.0),
          reason: 'the badge must not change the row height or wrap it');
    }
    expect(find.byType(Badge), findsOneWidget);
    final badgeText = find.descendant(
        of: find.byType(Badge), matching: find.byType(Text));
    expect(badgeText, findsOneWidget);
    final buttons = find.byType(IconButton);
    final labelRect = tester.getRect(badgeText);
    final queueRect = tester.getRect(buttons.at(4));
    expect(labelRect.overlaps(queueRect), isFalse,
        reason: 'badge label $labelRect paints over the queue button '
            '$queueRect');
    // The badge sits at the top-right corner in tonal colours and must not
    // cover the moon glyph centre, and it stays inside the 320dp row.
    final badge = tester.widget<Badge>(find.byType(Badge));
    final scheme =
        Theme.of(tester.element(find.byType(Badge))).colorScheme;
    expect(badge.backgroundColor, scheme.secondaryContainer);
    expect(badge.textColor, scheme.onSecondaryContainer);
    final iconRect = tester.getRect(find.byIcon(Icons.bedtime_outlined));
    expect(labelRect.contains(iconRect.center), isFalse,
        reason: 'badge label $labelRect covers the sleep icon centre '
            '$iconRect');
    expect(labelRect.left, greaterThanOrEqualTo(0));
    expect(labelRect.right, lessThanOrEqualTo(320));
    await tester.tap(buttons.at(3));
    await tester.pump();
    expect(taps, ['sleep']);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('sleep badge with a time timer also clears the queue at 2x',
      (tester) async {
    final taps = <String>[];
    PlayerService.instance.setSleepTimer(const Duration(minutes: 12));
    addTearDown(() => PlayerService.instance.cancelSleepTimer());
    await pumpControls(tester,
        width: 320, textScale: 2.0, taps: taps, sleepActive: true);

    expect(tester.takeException(), isNull);
    final centers = iconButtonCenters(tester);
    final top = centers.first.dy;
    for (final center in centers) {
      expect((center.dy - top).abs(), lessThan(2.0));
    }
    expect(find.byType(Badge), findsOneWidget);
    final badgeText = find.descendant(
        of: find.byType(Badge), matching: find.byType(Text));
    final buttons = find.byType(IconButton);
    final labelRect = tester.getRect(badgeText);
    final queueRect = tester.getRect(buttons.at(4));
    expect(labelRect.overlaps(queueRect), isFalse,
        reason: 'badge label $labelRect paints over the queue button '
            '$queueRect');
    final iconRect = tester.getRect(find.byIcon(Icons.bedtime_outlined));
    expect(labelRect.contains(iconRect.center), isFalse,
        reason: 'badge label $labelRect covers the sleep icon centre '
            '$iconRect');
    expect(labelRect.left, greaterThanOrEqualTo(0));
    expect(labelRect.right, lessThanOrEqualTo(320));
    await tester.pumpWidget(const SizedBox());
    // Cancel inside the body: the binding verifies pending timers before
    // addTearDown callbacks run.
    PlayerService.instance.cancelSleepTimer();
  });

  // The time label is five chars even at 1x text, which was wide enough
  // to paint over the queue button when the badge pull-back only grew at
  // large text scales. The queue must stay clear at every scale, and a
  // long timer must stay compact instead of growing a sixth or seventh
  // character back over the favourite button.
  testWidgets('time badge clears the queue at 1x and stays compact at 12h',
      (tester) async {
    final taps = <String>[];

    PlayerService.instance.setSleepTimer(const Duration(minutes: 45));
    await pumpControls(tester,
        width: 320, textScale: 1.0, taps: taps, sleepActive: true);
    var badgeText = find.descendant(
        of: find.byType(Badge), matching: find.byType(Text));
    var labelRect = tester.getRect(badgeText);
    var queueRect = tester.getRect(find.byType(IconButton).at(4));
    expect(labelRect.overlaps(queueRect), isFalse,
        reason: 'time badge $labelRect paints over the queue button '
            '$queueRect at 1x text');
    await tester.pumpWidget(const SizedBox());
    PlayerService.instance.cancelSleepTimer();

    PlayerService.instance.setSleepTimer(const Duration(hours: 12));
    await pumpControls(tester,
        width: 320, textScale: 2.0, taps: taps, sleepActive: true);
    expect(find.text('11:59'), findsOneWidget,
        reason: 'a 12 hour timer must paint as hours:minutes, not the '
            'six character 719:59');
    badgeText = find.descendant(
        of: find.byType(Badge), matching: find.byType(Text));
    labelRect = tester.getRect(badgeText);
    queueRect = tester.getRect(find.byType(IconButton).at(4));
    expect(labelRect.overlaps(queueRect), isFalse,
        reason: 'long time badge $labelRect paints over the queue button '
            '$queueRect');
    final favoriteRect = tester.getRect(find.byType(IconButton).at(2));
    expect(labelRect.overlaps(favoriteRect), isFalse,
        reason: 'long time badge $labelRect paints over the favourite '
            'button $favoriteRect');
    expect(labelRect.left, greaterThanOrEqualTo(0));
    await tester.pumpWidget(const SizedBox());
    PlayerService.instance.cancelSleepTimer();
  });

  testWidgets('song count badge caps the painted count at 99+', (tester) async {
    final taps = <String>[];
    PlayerService.instance.setSleepTimerBySongs(150);
    addTearDown(() => PlayerService.instance.cancelSleepTimer());
    await pumpControls(tester,
        width: 320, textScale: 2.0, taps: taps, sleepActive: true);

    expect(find.text('99+'), findsOneWidget,
        reason: 'a count past 99 must not widen the painted badge');
    final badgeText = find.descendant(
        of: find.byType(Badge), matching: find.byType(Text));
    final labelRect = tester.getRect(badgeText);
    final queueRect = tester.getRect(find.byType(IconButton).at(4));
    expect(labelRect.overlaps(queueRect), isFalse,
        reason: 'capped badge $labelRect paints over the queue button '
            '$queueRect');
    await tester.pumpWidget(const SizedBox());
  });

  // At normal scale the badge must also clear the glyph itself, not just
  // its centre: the label bottom stays above the icon box top (the glyph
  // sits inside that box), and tapping the button still fires sleep.
  testWidgets('sleep badge clears the moon glyph at phone width',
      (tester) async {
    final taps = <String>[];
    PlayerService.instance.setSleepTimer(const Duration(minutes: 45));
    await pumpControls(tester,
        width: 360, textScale: 1.0, taps: taps, sleepActive: true);

    expect(tester.takeException(), isNull);
    final badgeText = find.descendant(
        of: find.byType(Badge), matching: find.byType(Text));
    final labelRect = tester.getRect(badgeText);
    final iconRect = tester.getRect(find.byIcon(Icons.bedtime_outlined));
    expect(labelRect.contains(iconRect.center), isFalse,
        reason: 'badge label $labelRect covers the sleep icon centre '
            '$iconRect');
    expect(labelRect.bottom, lessThanOrEqualTo(iconRect.top + 4),
        reason: 'badge label $labelRect hangs over the moon glyph box '
            '$iconRect');
    await tester.tap(find.byIcon(Icons.bedtime_outlined));
    await tester.pump();
    expect(taps, ['sleep']);
    await tester.pumpWidget(const SizedBox());
    PlayerService.instance.cancelSleepTimer();
  });
}
