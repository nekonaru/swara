import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swara/widgets/eq_controls.dart';

// Sweep guards for large-text layout risks found outside the dashboard,
// splash and folder screens. The EQ visualizer is pumped directly; the
// sleep sheet wheel, the synced lyrics list and the user-data app bar
// titles need playback or database state, so they are pinned by source
// guards in the repo style.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  testWidgets('EQ visualizer bands fit at 2.3x on a 320dp width',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2.3),
          ),
          child: child!,
        ),
        home: const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: EqVisualizer(preset: 'Pop'),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    for (final label in kBandLabels) {
      expect(find.text(label), findsOneWidget);
    }
  });

  test('sleep picker boxes grow with text instead of fixed heights', () {
    final sheet = read('lib/widgets/sleep_timer_sheet.dart');
    // The album or playlist mode message wrapped past its fixed 120dp box
    // at a 2.3x scale. It is now a minimum height.
    expect(sheet.contains('minHeight: 120'), isTrue);
    expect(sheet.contains('height: 120,'), isFalse);
    // The song wheel item extent and its divider gap follow the text
    // scale instead of staying at a fixed 52dp that the selected 26sp
    // number outgrows.
    expect(sheet.contains('scaledRowHeight(context, 52)'), isTrue);
    expect(sheet.contains('itemExtent: 52,'), isFalse);
  });

  test('synced lyrics rows scale with text in list and scroll math', () {
    final player = read('lib/screens/player_screen.dart');
    expect(player.contains("import '../utils/row_layout.dart';"), isTrue);
    expect(
        player.contains('scaledRowHeight(context, _kLrcLineHeight'), isTrue);
    // The list must not keep the raw fixed extent.
    expect(player.contains('itemExtent: _karaokeMode'), isFalse);
  });

  test('user-data app bar titles ellipsize on one line', () {
    // Each title below is unbounded user data. At a 2.3x scale a long
    // name wrapped past the toolbar height and clipped, so every one is
    // pinned to a single ellipsized line.
    void checkTitle(String source, String needle) {
      final at = source.indexOf(needle);
      expect(at, greaterThanOrEqualTo(0), reason: 'missing $needle');
      final window = source.substring(at, at + 200);
      expect(window.contains('maxLines: 1'), isTrue, reason: needle);
      expect(window.contains('TextOverflow.ellipsis'), isTrue,
          reason: needle);
    }

    checkTitle(read('lib/screens/playlist_detail_screen.dart'),
        'Text(widget.playlistName,');
    checkTitle(read('lib/screens/albums_screen.dart'), 'Text(album,');
    final extra = read('lib/screens/extra_screens.dart');
    checkTitle(extra, 'Text(artist,');
    checkTitle(extra, 'Text(genre,');
  });
}
