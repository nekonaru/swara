import 'package:flutter_test/flutter_test.dart';
import 'package:swara/models/song.dart';
import 'package:swara/utils/tag_cleanup.dart';

Song song({
  int id = 1,
  String path = '/storage/Music/Album/Track.mp3',
  String title = 'Track',
  String artist = 'Artist',
  String album = 'Album',
}) =>
    Song(id: id, filePath: path, title: title, artist: artist, album: album);

void main() {
  group('cleanSongTitle', () {
    test('strips a leading track number and an extension', () {
      expect(cleanSongTitle('01 - Hello'), 'Hello');
      expect(cleanSongTitle('02. World'), 'World');
      expect(cleanSongTitle('3) Third'), 'Third');
      expect(cleanSongTitle('Song.mp3'), 'Song');
      expect(cleanSongTitle('  A   B  '), 'A B');
    });

    test('keeps the original when nothing is left', () {
      // The trailing space is collapsed before the emptiness check.
      expect(cleanSongTitle('01 - '), '01 -');
      expect(cleanSongTitle(''), '');
    });

    test('does not eat a title that merely starts with a number', () {
      expect(cleanSongTitle('99 Luftballons'), '99 Luftballons');
    });
  });

  group('meaningfulFolderName', () {
    test('returns the parent folder unless it is generic', () {
      expect(meaningfulFolderName('/storage/Music/Radiohead/OK.mp3'),
          'Radiohead');
      expect(meaningfulFolderName('/storage/Download/x.mp3'), isNull);
      expect(meaningfulFolderName('/storage/Music/a.mp3'), isNull);
      expect(meaningfulFolderName('a.mp3'), isNull);
      expect(meaningfulFolderName(r'C:\Music\Live\a.mp3'), 'Live');
    });
  });

  group('buildOrganizePlan', () {
    test('fixes unknown tags from the folder and skips clean songs', () {
      final messy = song(
        id: 1,
        path: '/storage/Music/Radiohead/01 - Creep.mp3',
        title: '01 - Creep',
        artist: 'Unknown Artist',
        album: 'Unknown Album',
      );
      final clean = song(id: 2, path: '/storage/Music/Radiohead/OK.mp3');
      final plan = buildOrganizePlan([messy, clean]);
      expect(plan, hasLength(1));
      final entry = plan.first;
      expect(entry.title, 'Creep');
      expect(entry.artist, 'Radiohead');
      expect(entry.album, 'Radiohead');
      expect(entry.changed, isTrue);
    });

    test('leaves an unknown artist alone when the folder is generic', () {
      final plan = buildOrganizePlan([
        song(
          id: 3,
          path: '/storage/Download/a.mp3',
          title: '01 - Something',
          artist: 'Unknown Artist',
        ),
      ]);
      expect(plan, hasLength(1));
      expect(plan.first.title, 'Something');
      expect(plan.first.artist, 'Unknown Artist');
    });
  });
}
