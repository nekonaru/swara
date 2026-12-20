import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guard: the privacy policy ships in both languages and stays reachable from
// both READMEs and the About section.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('privacy policy exists in English and Indonesian', () {
    final en = read('PRIVACY.md');
    final id = read('PRIVACY.id.md');
    expect(en, contains('no analytics'));
    expect(en, contains('lrclib'));
    expect(en, contains('GitHub'));
    expect(id, contains('tidak ada analitik'));
    expect(id, contains('lrclib'));
    // The owner's rule: no em dash or en dash anywhere.
    for (final text in [en, id]) {
      expect(text.contains('\u2014'), isFalse);
      expect(text.contains('\u2013'), isFalse);
    }
  });

  test('both READMEs link the policy', () {
    expect(read('README.md'), contains('[`PRIVACY.md`](PRIVACY.md)'));
    expect(
        read('README.id.md'), contains('[`PRIVACY.id.md`](PRIVACY.id.md)'));
  });

  test('the About section offers the policy', () {
    final settings = read('lib/screens/settings_screen.dart');
    expect(settings.contains('settingsPrivacyPolicy'), isTrue);
    expect(settings.contains('PRIVACY.md'), isTrue);
    expect(settings.contains('PRIVACY.id.md'), isTrue);
  });
}
