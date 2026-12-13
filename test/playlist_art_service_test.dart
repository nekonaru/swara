import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:swara/models/song.dart';
import 'package:swara/services/playlist_art_service.dart';

// Guards the collage build against duplicate concurrent work: the
// collections screen and the detail screen can both ask for the same
// playlist art at once, and a tile re-resolving art while a build is
// still running must see the finished collage, not the stale answer
// from before the build started.
void main() {
  // The build evicts the stale image cache entry, which needs a binding.
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;
  late List<Song> songs;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('swara_art_build');
    PlaylistArtService.debugSetDocsPath(tempDir.path);
    final coverBytes = img.encodeJpg(img.Image(width: 8, height: 8));
    songs = <Song>[];
    for (var i = 0; i < 4; i++) {
      final cover = File(p.join(tempDir.path, 'cover$i.jpg'))
        ..writeAsBytesSync(coverBytes);
      songs.add(Song(
        id: 9100 + i,
        filePath: p.join(tempDir.path, 'song$i.mp3'),
        title: 'Song $i',
        artist: 'Artist',
        album: 'Album',
        albumArtPath: cover.path,
      ));
    }
  });

  tearDown(() async {
    PlaylistArtService.debugSetDocsPath(null);
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('concurrent builds for the same songs compose once', () async {
    final first = PlaylistArtService.buildPlaylistArt(9201, songs);
    final second = PlaylistArtService.buildPlaylistArt(9201, songs);
    final results = await Future.wait(<Future<File?>>[first, second]);

    expect(PlaylistArtService.debugComposeCount, 1,
        reason: 'two concurrent builds for one playlist must share the '
            'single compose instead of running it twice');
    for (final file in results) {
      expect(file, isNotNull);
      expect(await file!.exists(), isTrue);
      expect(await file.length(), greaterThan(0));
    }
  });

  test('a forced re-resolve waits for the running build', () async {
    final build = PlaylistArtService.buildPlaylistArt(9202, songs);
    // The tile/header re-resolve that races the still running build.
    final resolved =
        PlaylistArtService.existingArt(9202, forceRefresh: true);

    final built = await build;
    final found = await resolved;
    expect(built, isNotNull);
    expect(found, isNotNull,
        reason: 'resolving while the collage is still composing must '
            'wait for it instead of caching the pre-build miss');
    expect(found!.path, built!.path);
  });
}
