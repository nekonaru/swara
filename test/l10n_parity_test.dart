import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the localization contract:
/// every message key in app_en.arb must exist in app_id.arb with the same
/// placeholder set. A missing Indonesian entry silently falls back to
/// English at runtime, and a missing placeholder would throw on format.
void main() {
  Map<String, dynamic> loadArb(String name) {
    final file = File('lib/l10n/$name.arb');
    expect(file.existsSync(), isTrue, reason: 'missing $name.arb');
    return json.decode(file.readAsStringSync()) as Map<String, dynamic>;
  }

  Set<String> placeholderNames(Map<String, dynamic> metadata, String key) {
    final meta = metadata['@$key'];
    if (meta is! Map) return const {};
    final placeholders = meta['placeholders'];
    if (placeholders is! Map) return const {};
    return placeholders.keys.map((k) => k.toString()).toSet();
  }

  Set<String> messageKeys(Map<String, dynamic> arb) =>
      arb.keys.where((k) => !k.startsWith('@')).toSet();

  test('app_id.arb has every message key from app_en.arb', () {
    final en = loadArb('app_en');
    final id = loadArb('app_id');
    final enKeys = messageKeys(en);
    final idKeys = messageKeys(id);
    final missing = enKeys.where((k) => !idKeys.contains(k)).toSet();
    expect(
      missing,
      isEmpty,
      reason: 'Indonesian translation missing for: ${missing.join(', ')}',
    );
  });

  test('no extra message key in app_id.arb', () {
    final en = loadArb('app_en');
    final id = loadArb('app_id');
    final extra = messageKeys(id).difference(messageKeys(en));
    expect(
      extra,
      isEmpty,
      reason: 'Indonesian has keys absent from English: ${extra.join(', ')}',
    );
  });

  test('placeholder sets match between English and Indonesian', () {
    final en = loadArb('app_en');
    final id = loadArb('app_id');
    final mismatched = <String>[];
    for (final key in messageKeys(en)) {
      final enPlaceholders = placeholderNames(en, key);
      final idPlaceholders = placeholderNames(id, key);
      if (enPlaceholders.length != idPlaceholders.length ||
          !enPlaceholders.containsAll(idPlaceholders)) {
        mismatched.add(key);
      }
    }
    expect(
      mismatched,
      isEmpty,
      reason: 'placeholder mismatch on: ${mismatched.join(', ')}',
    );
  });

  test('every placeholder appears in its English message', () {
    final en = loadArb('app_en');
    final missing = <String>[];
    for (final key in messageKeys(en)) {
      final message = en[key];
      if (message is! String) continue;
      for (final placeholder in placeholderNames(en, key)) {
        if (!message.contains('{$placeholder}')) missing.add('$key/$placeholder');
      }
    }
    expect(
      missing,
      isEmpty,
      reason: 'placeholder not used in message: ${missing.join(', ')}',
    );
  });

  test('every placeholder appears in its Indonesian message', () {
    final id = loadArb('app_id');
    final missing = <String>[];
    for (final key in messageKeys(id)) {
      final message = id[key];
      if (message is! String) continue;
      for (final placeholder in placeholderNames(id, key)) {
        if (!message.contains('{$placeholder}')) missing.add('$key/$placeholder');
      }
    }
    expect(
      missing,
      isEmpty,
      reason: 'placeholder not used in Indonesian message: ${missing.join(', ')}',
    );
  });

  test('placeholder types match between English and Indonesian', () {
    final en = loadArb('app_en');
    final id = loadArb('app_id');
    String typeOf(Map<String, dynamic> arb, String key, String name) {
      final meta = arb['@$key'];
      if (meta is! Map) return 'Object';
      final placeholders = meta['placeholders'];
      if (placeholders is! Map) return 'Object';
      final placeholder = placeholders[name];
      if (placeholder is! Map) return 'Object';
      return (placeholder['type'] ?? 'Object').toString();
    }

    final mismatched = <String>[];
    for (final key in messageKeys(en)) {
      for (final name in placeholderNames(en, key)) {
        if (typeOf(en, key, name) != typeOf(id, key, name)) {
          mismatched.add('$key/$name');
        }
      }
    }
    expect(
      mismatched,
      isEmpty,
      reason: 'placeholder type mismatch: ${mismatched.join(', ')}',
    );
  });

  test('generated localizations are not stale', () {
    // A committed gen file that lags behind the ARBs silently serves old
    // strings until someone runs gen-l10n, so every key must be generated.
    final en = loadArb('app_en');
    final base = File('lib/l10n/gen/app_localizations.dart').readAsStringSync();
    final enGen =
        File('lib/l10n/gen/app_localizations_en.dart').readAsStringSync();
    final idGen =
        File('lib/l10n/gen/app_localizations_id.dart').readAsStringSync();
    final stale = <String>[];
    for (final key in messageKeys(en)) {
      final declared = RegExp('String (get )?${RegExp.escape(key)}\\b');
      if (!declared.hasMatch(base)) stale.add('$key (base)');
      if (!declared.hasMatch(enGen)) stale.add('$key (en)');
      if (!declared.hasMatch(idGen)) stale.add('$key (id)');
    }
    expect(
      stale,
      isEmpty,
      reason: 'run flutter gen-l10n, missing: ${stale.join(', ')}',
    );
  });
}