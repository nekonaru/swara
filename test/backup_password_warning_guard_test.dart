import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swara/l10n/v8_strings.dart';
import 'package:swara/providers/language_provider.dart';

// Guard: an export without a password writes readable plain text, so the
// dialog must say that while the password field is empty.
void main() {
  test('the export dialog warns while the password field is empty', () {
    final settings = File('lib/screens/settings_screen.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    final from = settings.indexOf('Future<void> _exportData()');
    final to = settings.indexOf('Future<void> _importData()');
    expect(from, greaterThanOrEqualTo(0));
    expect(to, greaterThan(from));
    final export = settings.substring(from, to);
    expect(export.contains('V8.backupPasswordEmptyWarning'), isTrue);
    expect(export.contains('ValueListenableBuilder<TextEditingValue>'), isTrue,
        reason: 'the warning must follow the field as it is typed');
    expect(export.contains('valueListenable: passwordController'), isTrue);
    expect(export.contains('value.text.isEmpty'), isTrue,
        reason: 'the warning is only for the empty password case');
  });

  test('the warning exists in English and Indonesian', () {
    final provider = LanguageProvider.instance;
    final previous = provider.locale;
    try {
      provider.locale = const Locale('en');
      expect(V8.backupPasswordEmptyWarning, contains('plain text'));
      provider.locale = const Locale('id');
      expect(V8.backupPasswordEmptyWarning, contains('teks biasa'));
    } finally {
      provider.locale = previous;
    }
  });
}
