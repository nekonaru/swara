import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:swara/utils/backup_crypto.dart';

void main() {
  // Small iteration count keeps the suite fast; production uses the default.
  const iterations = 1000;

  group('backup encryption', () {
    test('round trips a payload with the right password', () {
      const plain = '{"version":1,"playlists":[{"name":"Mix"}]}';
      final encrypted = encryptBackup(plain, 'hunter2', iterations: iterations);
      expect(encrypted, startsWith(kEncryptedBackupPrefixV2));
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

    test('a legacy v1 envelope still decrypts', () {
      // v1 is the same salt | nonce | ciphertext | tag layout without the
      // stored iteration count, so stripping those four bytes from a v2
      // envelope built with the legacy cost yields a real v1 envelope.
      const plain = '{"version":1}';
      final v2 = encryptBackup(plain, 'pw',
          iterations: kLegacyBackupKdfIterations);
      final payload = base64Decode(
          v2.substring(kEncryptedBackupPrefixV2.length));
      final v1Bytes = <int>[
        ...payload.sublist(0, 28),
        ...payload.sublist(32),
      ];
      final v1 = '$kEncryptedBackupPrefix${base64Encode(v1Bytes)}';
      expect(decryptBackup(v1, 'pw'), plain);
    });

    test('the stored KDF cost is bounded', () {
      final encrypted = encryptBackup('data', 'pw', iterations: 1000);
      final payload = base64Decode(
          encrypted.substring(kEncryptedBackupPrefixV2.length));
      // Rewrite the cost to an absurd value: rejected before running it.
      final bytes = [...payload];
      bytes[28] = 0x7F;
      bytes[29] = 0xFF;
      bytes[30] = 0xFF;
      bytes[31] = 0xFF;
      final crafted =
          '$kEncryptedBackupPrefixV2${base64Encode(bytes)}';
      expect(() => decryptBackup(crafted, 'pw'),
          throwsA(isA<BackupPasswordWrong>()));
      // A cost under the sanity floor is rejected the same way.
      final low = [...payload];
      low[28] = 0;
      low[29] = 0;
      low[30] = 0;
      low[31] = 1;
      expect(
          () => decryptBackup('$kEncryptedBackupPrefixV2${base64Encode(low)}',
              'pw'),
          throwsA(isA<BackupPasswordWrong>()));
    });

    test('a truncated envelope is rejected before any KDF work', () {
      // Salt and nonce only: shorter than the header plus the tag.
      final short = base64Encode(List<int>.filled(28, 0));
      expect(() => decryptBackup('$kEncryptedBackupPrefixV2$short', 'pw'),
          throwsA(isA<BackupPasswordWrong>()));
      expect(() => decryptBackup('$kEncryptedBackupPrefix$short', 'pw'),
          throwsA(isA<BackupPasswordWrong>()));
    });

    test('surrounding whitespace does not hide an envelope', () {
      final encrypted = encryptBackup('data', 'pw', iterations: 1000);
      expect(isEncryptedBackup('  \n$encrypted'), isTrue);
      expect(decryptBackup('  $encrypted  ', 'pw'), 'data');
    });

    test('a wrong password on a legacy v1 envelope is rejected', () {
      final v2 = encryptBackup('data', 'pw',
          iterations: kLegacyBackupKdfIterations);
      final payload = base64Decode(
          v2.substring(kEncryptedBackupPrefixV2.length));
      final v1Bytes = <int>[
        ...payload.sublist(0, 28),
        ...payload.sublist(32),
      ];
      final v1 = '$kEncryptedBackupPrefix${base64Encode(v1Bytes)}';
      expect(() => decryptBackup(v1, 'wrong'),
          throwsA(isA<BackupPasswordWrong>()));
    });

    test('detects the envelope', () {
      expect(isEncryptedBackup('{"version":1}'), isFalse);
      expect(isEncryptedBackup('  ${kEncryptedBackupPrefix}abc'), isTrue);
    });
  });
}
