import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// Prefix marking a backup string as an encrypted envelope,
/// `SWARA-ENC-1:<base64>`.
const String kEncryptedBackupPrefix = 'SWARA-ENC-1:';

// Binary layout after the prefix: salt(16) | nonce(12) | ciphertext | tag(16).
const int _saltLength = 16;
const int _nonceLength = 12;
const int _keyLength = 32;
const int _macBits = 128;

/// PBKDF2 iterations. High enough that a password guess is expensive, low
/// enough that a backup on a phone still finishes in a few seconds.
const int kBackupKdfIterations = 150000;

/// Thrown when an encrypted backup needs a password the caller did not give.
class BackupPasswordRequired implements Exception {
  const BackupPasswordRequired();
}

/// Thrown when the password does not open the backup. A wrong password and a
/// tampered file look identical on purpose: GCM only reports a bad tag.
class BackupPasswordWrong implements Exception {
  const BackupPasswordWrong();
}

/// True when [raw] is an encrypted envelope rather than plain JSON.
bool isEncryptedBackup(String raw) =>
    raw.trimLeft().startsWith(kEncryptedBackupPrefix);

Uint8List _randomBytes(int length) {
  final random = Random.secure();
  return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)));
}

Uint8List _deriveKey(String password, Uint8List salt, int iterations) {
  final kdf = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
    ..init(Pbkdf2Parameters(salt, iterations, _keyLength));
  return kdf.process(utf8.encode(password));
}

/// Encrypt [plaintext] with [password] into the envelope string.
///
/// An empty password returns the plaintext unchanged, so callers can pass an
/// optional password straight through. AES-256-GCM: the tag covers salt,
/// nonce and ciphertext because the salt and nonce are the GCM nonce input
/// (nonce) and key input (salt) of the decryption, so altering either makes
/// the tag check fail.
String encryptBackup(String plaintext, String password,
    {int iterations = kBackupKdfIterations}) {
  if (password.isEmpty) return plaintext;
  final salt = _randomBytes(_saltLength);
  final nonce = _randomBytes(_nonceLength);
  final key = _deriveKey(password, salt, iterations);
  final cipher = GCMBlockCipher(AESEngine())
    ..init(true,
        AEADParameters(KeyParameter(key), _macBits, nonce, Uint8List(0)));
  final ciphertext = cipher.process(utf8.encode(plaintext));
  final payload = BytesBuilder()
    ..add(salt)
    ..add(nonce)
    ..add(ciphertext);
  return '$kEncryptedBackupPrefix${base64Encode(payload.takeBytes())}';
}

/// Decrypt an envelope produced by [encryptBackup]. A plain string is
/// returned unchanged, so old unencrypted backups keep importing.
///
/// Throws [BackupPasswordRequired] for a missing password and
/// [BackupPasswordWrong] when the tag check fails, so callers can prompt
/// again instead of showing a generic parse error.
String decryptBackup(String raw, String password,
    {int iterations = kBackupKdfIterations}) {
  final trimmed = raw.trim();
  if (!trimmed.startsWith(kEncryptedBackupPrefix)) return trimmed;
  if (password.isEmpty) throw const BackupPasswordRequired();
  final Uint8List bytes;
  try {
    bytes = base64Decode(
        trimmed.substring(kEncryptedBackupPrefix.length).trim());
  } catch (_) {
    throw const BackupPasswordWrong();
  }
  if (bytes.length <= _saltLength + _nonceLength + _macBits ~/ 8) {
    throw const BackupPasswordWrong();
  }
  final salt = Uint8List.sublistView(bytes, 0, _saltLength);
  final nonce =
      Uint8List.sublistView(bytes, _saltLength, _saltLength + _nonceLength);
  final ciphertext = Uint8List.sublistView(bytes, _saltLength + _nonceLength);
  final key = _deriveKey(password, salt, iterations);
  try {
    final cipher = GCMBlockCipher(AESEngine())
      ..init(false,
          AEADParameters(KeyParameter(key), _macBits, nonce, Uint8List(0)));
    return utf8.decode(cipher.process(ciphertext));
  } on InvalidCipherTextException {
    throw const BackupPasswordWrong();
  } on FormatException {
    // Valid tag but non UTF-8 payload: still an unusable backup.
    throw const BackupPasswordWrong();
  }
}
