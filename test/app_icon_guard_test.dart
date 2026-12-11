import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guard for the launcher icon switch: the alias map keys are Dart-side
// names ("default", "wave", "note") and the values are the manifest
// alias class names. Building a ComponentName from a key or comparing a
// key against a class name silently leaves every alias untouched.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('icon switch enables the alias named by its class name', () {
    final kt = read(
      'android/app/src/main/kotlin/com/nikodwidharma/offline_music_player/'
      'MainActivity.kt',
    );
    expect(
      kt.contains('ComponentName(this@MainActivity, componentClass)'),
      isTrue,
    );
    expect(
      kt.contains('if (componentClass == desired)'),
      isTrue,
    );
    expect(
      kt.contains('ComponentName(this@MainActivity, name)'),
      isFalse,
    );
  });

  test('icon switch enables the desired alias before disabling others', () {
    final kt = read(
      'android/app/src/main/kotlin/com/nikodwidharma/offline_music_player/'
      'MainActivity.kt',
    );
    expect(
      kt.contains('ComponentName(this@MainActivity, desired)'),
      isTrue,
    );
    expect(
      kt.contains('aliases.getValue("default")'),
      isTrue,
    );
    final enabledAt = kt.indexOf('COMPONENT_ENABLED_STATE_ENABLED');
    final disabledAt = kt.indexOf('COMPONENT_ENABLED_STATE_DISABLED');
    expect(enabledAt, greaterThanOrEqualTo(0));
    expect(disabledAt, greaterThan(enabledAt),
        reason: 'disabling first leaves no enabled launcher alias');
  });
}
