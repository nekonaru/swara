import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guard for the dashboard cache fallback: _readDashboardCache promises that
// any cache problem means recompute, but _applyCachedDashboard casts fields
// the reader does not fully validate. The apply call must stay wrapped so a
// shape mismatch falls through to the fresh queries.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('a malformed cached dashboard falls back to fresh queries', () {
    final screen = read('lib/screens/dashboard_screen.dart');
    final load = screen.substring(
        screen.indexOf('Future<void> _load({bool forceRefresh = false})'),
        screen.indexOf('bool _isSameDay('));
    final apply = load.indexOf('await _applyCachedDashboard(cached);');
    final fresh = load.indexOf('final results = await Future.wait(futures);');
    expect(apply >= 0 && fresh > apply, isTrue,
        reason: 'the cache apply must be attempted before the fresh queries');
    final region = load.substring(apply - 200, apply);
    expect(region.contains('try {'), isTrue,
        reason: 'the apply must be guarded so its casts cannot reach the '
            'error state');
    expect(load.contains('fall through to the fresh queries'), isTrue);
  });
}
