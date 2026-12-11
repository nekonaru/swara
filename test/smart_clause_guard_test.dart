import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for crafted smart rule values: a non finite JSON number must be
// an unsupported criterion, not a throw out of evaluate.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('numeric criterion values are finite checked before toInt', () {
    final svc = read('lib/services/smart_playlist_service.dart');
    expect('rawDays is num && rawDays.isFinite'.allMatches(svc).length, 1);
    expect(
        'rawValue is num && rawValue.isFinite'.allMatches(svc).length, 1);
    // Ordering invariant, not just presence: a finite check in a comment
    // satisfies the counts above while an unguarded toInt still throws.
    // In each branch the check must come before the single toInt, and the
    // bad pattern (toInt on the raw value with no finite guard in the same
    // expression) must be absent.
    final days = svc.substring(
        svc.indexOf('final days ='), svc.indexOf('if (days == null'));
    expect(days.indexOf('isFinite'), lessThan(days.indexOf('.toInt()')),
        reason: 'the days value must be finite checked before toInt runs');
    expect('.toInt()'.allMatches(days).length, 1,
        reason: 'exactly one conversion, the guarded one');
    final value = svc.substring(svc.indexOf('final value = rawValue'),
        svc.indexOf('if (value == null'));
    expect(value.indexOf('isFinite'), lessThan(value.indexOf('.toInt()')),
        reason: 'the criterion value must be finite checked before toInt');
    expect('.toInt()'.allMatches(value).length, 1);
    expect(svc.contains('rawDays.toInt()') && !days.contains('isFinite'),
        isFalse);
  });
}
