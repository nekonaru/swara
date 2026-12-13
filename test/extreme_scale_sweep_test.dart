import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:swara/models/song.dart';
import 'package:swara/providers/library_provider.dart';
import 'package:swara/providers/language_provider.dart';
import 'package:swara/providers/playlist_provider.dart';
import 'package:swara/providers/theme_provider.dart';
import 'package:swara/screens/albums_screen.dart';
import 'package:swara/screens/bulk_edit_screen.dart';
import 'package:swara/screens/edit_metadata_screen.dart';
import 'package:swara/screens/missing_art_screen.dart';
import 'package:swara/screens/edit_lyrics_screen.dart';
import 'package:swara/screens/history_screen.dart';
import 'package:swara/screens/missing_lyrics_screen.dart';
import 'package:swara/screens/onboarding_screen.dart';
import 'package:swara/screens/settings_screen.dart';
import 'package:swara/screens/spotify_export_screen.dart';
// LabelManagerScreen loads labels from sqflite in initState, so it
// cannot be pumped in a widget test. Its title guard is source based.

// Extreme-scale sweep (320dp wide, 2.3x text). Screens whose data comes
// from an in-memory provider are pumped directly; screens that need
// sqflite in initState or on load are pinned by source guards instead.
void main() {
  Song song(int id, String title,
          {String album = 'A Very Long Album Name For Testing',
          String? lyrics}) =>
      Song(
        id: id,
        filePath: '/music/$id.mp3',
        title: title,
        artist: 'A Very Long Artist Name For Testing',
        album: album,
        durationMs: 213000,
        lyrics: lyrics,
      );

  Future<void> pumpScaled(
    WidgetTester tester,
    Widget home, {
    Size size = const Size(320, 640),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2.3)),
          child: child!,
        ),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: home,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Widget withLibrary(Widget home, LibraryProvider lib) =>
      ChangeNotifierProvider<LibraryProvider>.value(value: lib, child: home);

  testWidgets('albums header fits at 2.3x on a 320dp width', (tester) async {
    final lib = LibraryProvider()
      ..songs = [
        song(1, 'One'),
        song(2, 'Two'),
        song(3, 'Three', album: 'Second Album With A Rather Long Name'),
      ];
    await pumpScaled(tester, withLibrary(const AlbumsScreen(), lib));
    expect(tester.takeException(), isNull);
    expect(find.byType(GridView), findsOneWidget);
  });

  testWidgets('albums empty state fits at 2.3x on a 320dp width',
      (tester) async {
    await pumpScaled(
        tester, withLibrary(const AlbumsScreen(), LibraryProvider()));
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing art and lyrics bars fit at 2.3x on 320dp',
      (tester) async {
    final lib = LibraryProvider()
      ..songs = [song(1, 'One'), song(2, 'Two')];
    await pumpScaled(tester, withLibrary(const MissingArtScreen(), lib));
    expect(tester.takeException(), isNull,
        reason: 'missing art toolbar overflowed at 2.3x');
    await pumpScaled(tester, withLibrary(const MissingLyricsScreen(), lib));
    expect(tester.takeException(), isNull,
        reason: 'missing lyrics toolbar overflowed at 2.3x');
  });

  testWidgets('edit lyrics toolbar and title fit at 2.3x on 320dp',
      (tester) async {
    final lib = LibraryProvider();
    const longTitle =
        'A Very Long Song Title That Keeps Going And Going For Testing';
    await pumpScaled(
        tester,
        withLibrary(
            EditLyricsScreen(
                song: song(1, longTitle, lyrics: 'line one\nline two')),
            lib));
    expect(tester.takeException(), isNull);
  });

  testWidgets('history error branch fits at 2.3x on a 320dp width',
      (tester) async {
    // No sqflite in the test environment, so the load fails and the
    // screen shows its error branch with the exception text.
    await pumpScaled(tester, const HistoryScreen());
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('spotify export rows fit at 2.3x on a 320dp width',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpScaled(
        tester, SpotifyExportScreen(songs: [song(1, 'One'), song(2, 'Two')]));
    expect(tester.takeException(), isNull);
  });

  test('label manager rows ellipsize the label beside four buttons', () {
    final source = File('lib/screens/label_manager_screen.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    final at = source.indexOf('title: Text(label,');
    expect(at, greaterThanOrEqualTo(0), reason: 'missing label title');
    final window = source.substring(at, at + 160);
    expect(window.contains('maxLines: 1'), isTrue);
    expect(window.contains('TextOverflow.ellipsis'), isTrue);
  });

  // The screens below already fit at 2.3x (verified by pumping during
  // the sweep); these guards keep them that way.

  testWidgets('bulk edit and metadata forms fit at 2.3x on 320dp',
      (tester) async {
    final lib = LibraryProvider();
    await pumpScaled(
        tester,
        withLibrary(
            BulkEditScreen(songs: [song(1, 'One'), song(2, 'Two')]), lib));
    expect(tester.takeException(), isNull, reason: 'bulk edit overflowed');
    await pumpScaled(
        tester, withLibrary(EditMetadataScreen(song: song(1, 'One')), lib));
    expect(tester.takeException(), isNull, reason: 'metadata overflowed');
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull,
        reason: 'metadata form bottom overflowed');
  });

  testWidgets('onboarding pages fit at 2.3x on 320x480', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await pumpScaled(tester, const OnboardingScreen(),
        size: const Size(320, 480));
    expect(tester.takeException(), isNull, reason: 'page 1 overflowed');
    await tester.tap(find.byType(FilledButton).first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'page 2 overflowed');
    await tester.tap(find.byType(FilledButton).first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull, reason: 'page 3 overflowed');
  });

  testWidgets('settings fits at 2.3x on 320dp while scrolling',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final lib = LibraryProvider();
    await pumpScaled(
      tester,
      MultiProvider(
        providers: [
          ChangeNotifierProvider<LibraryProvider>.value(value: lib),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider.value(value: LanguageProvider.instance),
          ChangeNotifierProvider(create: (_) => PlaylistProvider()),
        ],
        child: const SettingsScreen(),
      ),
      size: const Size(320, 480),
    );
    expect(tester.takeException(), isNull, reason: 'settings top overflowed');
    final list = find.byType(ListView).first;
    for (var i = 0; i < 12; i++) {
      await tester.drag(list, const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull, reason: 'settings scroll $i');
    }
  });
}
