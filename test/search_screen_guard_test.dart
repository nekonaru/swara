import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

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
}
