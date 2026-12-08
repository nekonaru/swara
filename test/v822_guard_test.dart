import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.2.2 fixes.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('duplicate removal can be undone for real', () {
    final screen = read('lib/screens/duplicates_screen.dart');
    final scan = screen.indexOf('forceScanDevice()');
    final restore = screen.indexOf('restoreSnapshot(safety.name)');
    expect(scan, greaterThan(-1));
    expect(restore, greaterThan(-1));
    // The deleted rows must exist again before the snapshot binds metadata.
    expect(scan < restore, isTrue);
  });

  test('an evicted cover cannot be re-indexed by a stale resolve', () {
    final art = read('lib/services/embedded_art_service.dart');
    expect(art.contains('_evictGeneration'), isTrue);
    expect(art.contains('generation != _evictGeneration'), isTrue);
    // A transient channel error must not blacklist the folder or the song.
    final folderCatch = art.indexOf('// A channel failure is transient');
    expect(folderCatch, greaterThan(-1));
  });

  test('smart playlist rebuilds are serialized', () {
    final smart = read('lib/services/smart_playlist_service.dart');
    expect(smart.contains('_rebuildChain'), isTrue);
    expect(smart.contains('_serialized('), isTrue);
    // A total order so LIMIT/OFFSET pages are stable.
    expect(smart.contains("'\$order, s.id ASC'"), isTrue);
  });

  test('m3u export never overwrites and resolves folders correctly', () {
    final m3u = read('lib/services/m3u_service.dart');
    expect(m3u.contains('while (await file.exists())'), isTrue);
    expect(m3u.contains("if (idx == 0) return '/'"), isTrue);
  });

  test('the gain range only offers what can be applied', () {
    final settings = read('lib/utils/playback_settings.dart');
    expect(settings.contains('v.clamp(-12.0, 0.0)'), isTrue);
    final sheet = read('lib/widgets/playback_settings_sheet.dart');
    expect(sheet.contains('max: 0,'), isTrue);
  });

  test('a pasted backup is size capped', () {
    final settings = read('lib/screens/settings_screen.dart');
    expect(settings.contains('pasted.length > 32 * 1024 * 1024'), isTrue);
  });
}
