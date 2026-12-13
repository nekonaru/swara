import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:swara/l10n/gen/app_localizations.dart';
import 'package:swara/providers/language_provider.dart';
import 'package:swara/providers/library_provider.dart';
import 'package:swara/providers/playlist_provider.dart';
import 'package:swara/providers/theme_provider.dart';
import 'package:swara/screens/search_screen.dart';

// Guards the advanced filters on the search screen.
void main() {
  test('a filter whose option disappeared is reset before build', () {
    final source = File('lib/screens/search_screen.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    final options = source.substring(
        source.indexOf('void _ensureFilterOptions('),
        source.indexOf('// Multi-select state for song results'));
    // DropdownButton asserts when its value is not exactly one of the
    // items. A rescan, a delete or a restore can remove the option while
    // its filter is still selected, so each one must be dropped.
    expect(options.contains('!_genreOptions.contains(_genreFilter)'), isTrue);
    expect(options.contains('!_yearOptions.contains(_yearFilter)'), isTrue);
    expect(options.contains('!_labelOptions.contains(_labelFilter)'), isTrue);
  });

  // At 2x text on a 320dp phone the filter dropdown hints and the empty
  // results prompt used to overflow their rows. The dropdowns are
  // width-bounded with ellipsized text, and the empty state scrolls.
  testWidgets('search fits 320dp at 2x text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider.value(value: LanguageProvider.instance),
        ChangeNotifierProvider(create: (_) => LibraryProvider()),
        ChangeNotifierProvider(create: (_) => PlaylistProvider()),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2.0),
          ),
          child: SearchScreen(),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
