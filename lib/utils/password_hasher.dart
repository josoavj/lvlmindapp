import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

/// Hache et vérifie les mots de passe avec PBKDF2-HMAC-SHA256.
///
/// Format stocké : `pbkdf2_sha256$<itérations>$<sel base64>$<hash base64>`.
/// L'ancien format SHA256 hexadécimal (sans sel) reste vérifiable pour
/// permettre la migration des comptes existants.
class PasswordHasher {
  PasswordHasher._();

  static const String _algorithm = 'pbkdf2_sha256';
  static const String _separator = r'$';
  static const int _iterations = 100000;
  static const int _saltLength = 16;
  static const int _derivedKeyLength = 32;
  static const int _hashBlockLength = 32;

  /// Hache un mot de passe avec un sel aléatoire.
  static String hash(String password) {
    final salt = _randomBytes(_saltLength);
    final derivedKey = _pbkdf2(password, salt, _iterations, _derivedKeyLength);
    return [
      _algorithm,
      _iterations.toString(),
      base64.encode(salt),
      base64.encode(derivedKey),
    ].join(_separator);
  }

  /// Vérifie un mot de passe contre un hash stocké (nouveau ou ancien format).
  static bool verify(String password, String storedHash) {
    if (storedHash.startsWith('$_algorithm$_separator')) {
      return _verifyPbkdf2(password, storedHash);
    }
    return _verifyLegacySha256(password, storedHash);
  }

  /// Indique si le hash doit être recalculé avec les paramètres actuels.
  static bool needsRehash(String storedHash) {
    if (!storedHash.startsWith('$_algorithm$_separator')) {
      return true;
    }
    final parts = storedHash.split(_separator);
    if (parts.length != 4) {
      return true;
    }
    final iterations = int.tryParse(parts[1]);
    return iterations == null || iterations < _iterations;
  }

  static bool _verifyPbkdf2(String password, String storedHash) {
    final parts = storedHash.split(_separator);
    if (parts.length != 4) {
      return false;
    }
    final iterations = int.tryParse(parts[1]);
    if (iterations == null || iterations <= 0) {
      return false;
    }
    try {
      final salt = base64.decode(parts[2]);
      final expectedKey = base64.decode(parts[3]);
      if (expectedKey.isEmpty) {
        return false;
      }
      final derivedKey =
          _pbkdf2(password, salt, iterations, expectedKey.length);
      return _constantTimeEquals(derivedKey, expectedKey);
    } on FormatException {
      return false;
    }
  }

  static bool _verifyLegacySha256(String password, String storedHash) {
    final expected = _decodeHex(storedHash);
    if (expected == null) {
      return false;
    }
    final actual = sha256.convert(utf8.encode(password)).bytes;
    return _constantTimeEquals(actual, expected);
  }

  /// PBKDF2 (RFC 8018) avec HMAC-SHA256.
  static Uint8List _pbkdf2(
    String password,
    List<int> salt,
    int iterations,
    int keyLength,
  ) {
    final hmac = Hmac(sha256, utf8.encode(password));
    final blockCount = (keyLength + _hashBlockLength - 1) ~/ _hashBlockLength;
    final output = BytesBuilder(copy: false);

    for (var blockIndex = 1; blockIndex <= blockCount; blockIndex++) {
      final blockInput = Uint8List(salt.length + 4)
        ..setRange(0, salt.length, salt)
        ..[salt.length] = (blockIndex >> 24) & 0xff
        ..[salt.length + 1] = (blockIndex >> 16) & 0xff
        ..[salt.length + 2] = (blockIndex >> 8) & 0xff
        ..[salt.length + 3] = blockIndex & 0xff;

      var iterationValue =
          Uint8List.fromList(hmac.convert(blockInput).bytes);
      final blockResult = Uint8List.fromList(iterationValue);

      for (var iteration = 1; iteration < iterations; iteration++) {
        iterationValue =
            Uint8List.fromList(hmac.convert(iterationValue).bytes);
        for (var i = 0; i < blockResult.length; i++) {
          blockResult[i] ^= iterationValue[i];
        }
      }
      output.add(blockResult);
    }

    return Uint8List.sublistView(output.takeBytes(), 0, keyLength);
  }

  static Uint8List _randomBytes(int length) {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(length, (_) => random.nextInt(256)),
    );
  }

  static Uint8List? _decodeHex(String value) {
    if (value.length != 64) {
      return null;
    }
    final bytes = Uint8List(value.length ~/ 2);
    for (var i = 0; i < bytes.length; i++) {
      final byte = int.tryParse(value.substring(i * 2, i * 2 + 2), radix: 16);
      if (byte == null) {
        return null;
      }
      bytes[i] = byte;
    }
    return bytes;
  }

  static bool _constantTimeEquals(List<int> first, List<int> second) {
    if (first.length != second.length) {
      return false;
    }
    var difference = 0;
    for (var i = 0; i < first.length; i++) {
      difference |= first[i] ^ second[i];
    }
    return difference == 0;
  }
}
