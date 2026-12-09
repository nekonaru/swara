import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.2.4 backup identity fix.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('identity keeps case and falls back to a folded index', () {
    final backup = read('lib/services/backup_service.dart');
    expect(backup.contains('byPathFolded'), isTrue);
    expect(backup.contains('foldBackupPath'), isTrue);
    // A duplicate path must not silently overwrite an earlier song.
    expect(backup.contains('byPath[normalizeBackupPath(path)] = id'), isFalse);
  });

  test('preview uses the same normalization as the importer', () {
    final backup = read('lib/services/backup_service.dart');
    final start = backup.indexOf('previewBackup');
    final end = backup.indexOf('static Future', start + 10);
    final preview = backup.substring(start, end);
    expect(preview.contains('normalizeBackupPath(path)'), isTrue);
    expect(preview.contains('localPaths.contains(path)'), isFalse);
  });
}
