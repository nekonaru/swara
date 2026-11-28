import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v7.0.0 consolidation release.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('database is self healing and indexed', () {
    final db = read('lib/services/db_helper.dart');
    expect(db.contains('_ensureSchema(db)'), isTrue);
    expect(db.contains('idx_bookmarks_song'), isTrue);
    expect(db.contains('idx_songs_genre_nocase'), isTrue);
    expect(db.contains('Future<List<int>> deleteSongsBulk('), isTrue);
    expect(db.contains('Future<List<int>> moveSongsToTrash('), isTrue);
    expect(db.contains('includeLyrics'), isTrue);
    final provider = read('lib/providers/library_provider.dart');
    expect(provider.contains('getAllSongs()'), isTrue);
  });

  test('hidden folders use one predicate', () {
    final scanner = read('lib/services/library_scanner.dart');
    expect(scanner.contains('isHiddenPath(track.data, excluded)'), isTrue);
    final dashboard = read('lib/screens/dashboard_screen.dart');
    expect(dashboard.contains('!isHiddenPath(s.filePath, excluded)'), isTrue);
    final format = read('lib/utils/format.dart');
    expect(format.contains('asciiFold('), isTrue);
  });

  test('bulk actions are batched and confirmed', () {
    final provider = read('lib/providers/library_provider.dart');
    expect(provider.contains('moveToTrashBulk('), isTrue);
    final lib = read('lib/screens/library_screen.dart');
    expect(lib.contains('moveToTrashBulk(songs)'), isTrue);
    final extra = read('lib/screens/extra_screens.dart');
    expect(extra.contains('_bulkRemoveFavorites'), isTrue);
    final manager = read('lib/screens/label_manager_screen.dart');
    expect(manager.contains('if (from.trim() == into.trim())'), isFalse);
    final db = read('lib/services/db_helper.dart');
    expect(db.contains('from.trim() == into.trim()'), isTrue);
  });

  test('heavy work moved off the UI path', () {
    final m3u = read('lib/services/m3u_service.dart');
    expect(m3u.contains('byName.putIfAbsent'), isTrue);
    expect(m3u.contains('_countByFileName('), isFalse);
    final catalog = read('lib/services/swara_browse_catalog.dart');
    expect(catalog.contains('getSongsByFolderPage('), isTrue);
    final main = read('lib/main.dart');
    expect(main.contains('WidgetSettingsService.queueLengthSync'), isTrue);
    final backup = read('lib/services/backup_service.dart');
    expect(backup.contains('await WidgetSettingsService.reload();'), isTrue);
    final home = read('lib/screens/home_screen.dart');
    expect(home.contains('motionDuration(context'), isTrue);
  });
}
