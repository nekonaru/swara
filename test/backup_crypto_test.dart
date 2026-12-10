import 'package:flutter_test/flutter_test.dart';
import 'package:swara/utils/backup_crypto.dart';

void main() {
  // Small iteration count keeps the suite fast; production uses the default.
  const iterations = 1000;

  group('backup encryption', () {
    test('round trips a payload with the right password', () {
      const plain = '{"version":1,"playlists":[{"name":"Mix"}]}';
      final encrypted = encryptBackup(plain, 'hunter2', iterations: iterations);
      expect(encrypted, startsWith(kEncryptedBackupPrefix));
      expect(encrypted.contains('playlists'), isFalse);
      expect(
          decryptBackup(encrypted, 'hunter2', iterations: iterations), plain);
    });

    test('an empty password leaves the backup plain', () {
      const plain = '{"version":1}';
      expect(encryptBackup(plain, '', iterations: iterations), plain);
      expect(decryptBackup(plain, '', iterations: iterations), plain);
    });

    test('a missing password is reported separately', () {
      final encrypted = encryptBackup('data', 'pw', iterations: iterations);
      expect(() => decryptBackup(encrypted, '', iterations: iterations),
          throwsA(isA<BackupPasswordRequired>()));
    });

    test('a wrong password fails the tag check', () {
      final encrypted = encryptBackup('data', 'pw', iterations: iterations);
      expect(() => decryptBackup(encrypted, 'wrong', iterations: iterations),
          throwsA(isA<BackupPasswordWrong>()));
    });

    test('a tampered payload is rejected', () {
      final encrypted = encryptBackup('data', 'pw', iterations: iterations);
      final body = encrypted.substring(kEncryptedBackupPrefix.length);
      final bytes = List<int>.of(body.codeUnits);
      // Flip one base64 character in the middle of the ciphertext.
      final index = bytes.length ~/ 2;
      bytes[index] = bytes[index] == 65 /* A */ ? 66 /* B */ : 65;
      final tampered =
          '$kEncryptedBackupPrefix${String.fromCharCodes(bytes)}';
      expect(() => decryptBackup(tampered, 'pw', iterations: iterations),
          throwsA(isA<BackupPasswordWrong>()));
    });

    test('garbage after the prefix is rejected, never crashes', () {
      expect(
          () => decryptBackup('${kEncryptedBackupPrefix}not base64!!', 'pw',
              iterations: iterations),
          throwsA(isA<BackupPasswordWrong>()));
      expect(
          () => decryptBackup('${kEncryptedBackupPrefix}AAAA', 'pw',
              iterations: iterations),
          throwsA(isA<BackupPasswordWrong>()));
    });

    test('two encryptions of the same text differ (random salt and nonce)',
        () {
      final a = encryptBackup('same', 'pw', iterations: iterations);
      final b = encryptBackup('same', 'pw', iterations: iterations);
      expect(a, isNot(b));
    });

    test('detects the envelope', () {
      expect(isEncryptedBackup('{"version":1}'), isFalse);
      expect(isEncryptedBackup('  ${kEncryptedBackupPrefix}abc'), isTrue);
    });
  });
}
