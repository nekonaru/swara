import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

// Guards for the v8.2.1 second audit pass.
void main() {
  String read(String path) =>
      File(path).readAsStringSync().replaceAll('\r\n', '\n');

  test('share intents are null safe and audio only', () {
    final activity = read(
        'android/app/src/main/kotlin/com/nikodwidharma/offline_music_player/MainActivity.kt');
    // ClipData items can carry a null uri (text/intent items).
    expect(activity.contains('clip.getItemAt(i).uri?.let'), isTrue);
    // An explicit intent bypasses the manifest mime filter.
    expect(activity.contains('contentResolver.getType(uri)'), isTrue);
    expect(activity.contains('startsWith("audio/")'), isTrue);
  });

  test('imports never leave a truncated file', () {
    final importer = read(
        'android/app/src/main/kotlin/com/nikodwidharma/offline_music_player/SwaraAudioImport.kt');
    expect(importer.contains('.part'), isTrue);
    expect(importer.contains('partial.renameTo(target)'), isTrue);
  });

  test('backup restore drops unmatched ids and keeps real folder case', () {
    final backup = read('lib/services/backup_service.dart');
    expect(backup.contains('songsPlaybackRaw = mappedPlayback'), isTrue);
    expect(backup.contains('entriesRaw = mappedEntries'), isTrue);
    expect(backup.contains('localFolders[normalizeBackupPath(key)]'), isTrue);
    // Imports cannot run concurrently.
    expect(backup.contains('_importChain'), isTrue);
  });

  test('a corrupt backup field cannot abort the import', () {
    final backup = read('lib/services/backup_service.dart');
    expect(backup.contains("raw['legacySongId'] as num?"), isFalse);
    expect(backup.contains("item['folderKey'] as String?"), isFalse);
    expect(backup.contains('version must be a number'), isTrue);
  });

  test('the search isolate recovers from death', () {
    final isolate = read('lib/services/search_isolate.dart');
    expect(isolate.contains('onExit:'), isTrue);
    expect(isolate.contains('onError:'), isTrue);
    expect(isolate.contains('_onIsolateDeath'), isTrue);
    // One long-lived reply subscription, not one per start.
    expect(isolate.contains('_replies.listen(_onReply)'), isTrue);
  });

  test('equalizer transitions are serialized', () {
    final eq = read('lib/services/equalizer_service.dart');
    expect(eq.contains('_attachChain'), isTrue);
    expect(eq.contains('Future<bool> _attachNow('), isTrue);
    expect(eq.contains('Future<void> _releaseNow('), isTrue);
  });

  test('snapshots share one size limit', () {
    final snapshots = read('lib/services/snapshot_service.dart');
    expect(snapshots.contains('maxSnapshotBytes'), isTrue);
    // Creation, preview and restore all check it.
    expect(snapshots.contains('await temp.length() > maxSnapshotBytes'), isTrue);
    expect(snapshots.contains('await file.length() > maxSnapshotBytes'), isTrue);
    expect(snapshots.contains('length > maxSnapshotBytes'), isTrue);
  });
}
