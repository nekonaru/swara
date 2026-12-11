import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
  }) async {
    tester.view.physicalSize = Size(width, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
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
                sleepActive: false,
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
}
