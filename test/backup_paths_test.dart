import 'package:flutter_test/flutter_test.dart';
import 'package:swara/utils/backup_paths.dart';

// Identity matching must never merge two different files into one song.
void main() {
  test('case is preserved so distinct files stay distinct', () {
    expect(
      normalizeBackupPath('/Music/A.mp3'),
      isNot(normalizeBackupPath('/Music/a.mp3')),
    );
    // The folded fallback still matches them, for old lowercased backups.
    expect(
      foldBackupPath('/Music/A.mp3'),
      foldBackupPath('/Music/a.mp3'),
    );
  });

  test('trailing spaces are part of the name, not padding', () {
    // Android allows a file name to end with a space; trimming would merge
    // these two songs and bind one's playlists and history to the other.
    expect(
      normalizeBackupPath('/Music/a.mp3 '),
      isNot(normalizeBackupPath('/Music/a.mp3')),
    );
  });

  test('separators and duplicate slashes collapse, trailing slash drops', () {
    expect(normalizeBackupPath('C:\\Music\\\\A.mp3/'), 'C:/Music/A.mp3');
    expect(normalizeBackupPath('/storage//emulated/0/'), '/storage/emulated/0');
  });

  test('percent escapes stay literal', () {
    // These used to decode to the same key and bind one song's data to the
    // other.
    expect(
      normalizeBackupPath('/Music/100%25.mp3'),
      isNot(normalizeBackupPath('/Music/100%.mp3')),
    );
    expect(normalizeBackupPath('/Music/a%2Fb.mp3'), '/Music/a%2Fb.mp3');
  });

  test('normalization is idempotent', () {
    const raw = 'C:\\Music\\Album\\Song.mp3';
    final once = normalizeBackupPath(raw);
    expect(normalizeBackupPath(once), once);
    expect(normalizeBackupPath(foldBackupPath(raw)), foldBackupPath(raw));
  });
}
