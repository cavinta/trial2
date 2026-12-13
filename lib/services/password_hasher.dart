import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

abstract class PasswordHasher {
  String hash(String secret);
  bool verify(String secret, String storedHash);
}

/// PBKDF2-HMAC-SHA256 password and recovery-code hasher with unique random salts
/// and constant-time comparison.
class Pbkdf2PasswordHasher implements PasswordHasher {
  static const String algorithmId = 'pbkdf2_sha256';
  static const int defaultIterations = 100000;
  static const int saltLengthBytes = 16;
  static const int keyLengthBytes = 32;

  final int iterations;
  final Random _random;

  Pbkdf2PasswordHasher({
    this.iterations = defaultIterations,
    Random? random,
  })  : assert(iterations >= 10000, 'Iterations must be at least 10,000'),
        _random = random ?? Random.secure();

  @override
  String hash(String secret) {
    final salt = Uint8List(saltLengthBytes);
    for (var i = 0; i < salt.length; i++) {
      salt[i] = _random.nextInt(256);
    }

    final derived = pbkdf2HmacSha256(
      passwordBytes: utf8.encode(secret),
      salt: salt,
      iterations: iterations,
      keyLength: keyLengthBytes,
    );

    final saltB64 = base64UrlEncode(salt);
    final hashB64 = base64UrlEncode(derived);
    return '$algorithmId\$$iterations\$$saltB64\$$hashB64';
  }

  @override
  bool verify(String secret, String storedHash) {
    final parts = storedHash.split('\$');
    if (parts.length != 4 || parts[0] != algorithmId) {
      return false;
    }

    final parsedIterations = int.tryParse(parts[1]);
    if (parsedIterations == null || parsedIterations <= 0) {
      return false;
    }

    late final Uint8List salt;
    late final Uint8List expected;
    try {
      salt = Uint8List.fromList(base64Url.decode(parts[2]));
      expected = Uint8List.fromList(base64Url.decode(parts[3]));
    } catch (_) {
      return false;
    }

    if (salt.isEmpty || expected.isEmpty) {
      return false;
    }

    final actual = pbkdf2HmacSha256(
      passwordBytes: utf8.encode(secret),
      salt: salt,
      iterations: parsedIterations,
      keyLength: expected.length,
    );

    return _constantTimeEquals(actual, expected);
  }

  /// Derives a key using PBKDF2-HMAC-SHA256 (RFC 8018).
  static Uint8List pbkdf2HmacSha256({
    required List<int> passwordBytes,
    required List<int> salt,
    required int iterations,
    required int keyLength,
  }) {
    if (iterations <= 0 || keyLength <= 0) {
      throw ArgumentError('Iterations and keyLength must be positive.');
    }

    final hmac = Hmac(sha256, passwordBytes);
    const hashLen = 32;
    final blockCount = (keyLength + hashLen - 1) ~/ hashLen;
    final output = Uint8List(blockCount * hashLen);
    final saltWithIndex = Uint8List(salt.length + 4)..setAll(0, salt);

    for (var block = 1; block <= blockCount; block++) {
      saltWithIndex[salt.length] = (block >> 24) & 0xff;
      saltWithIndex[salt.length + 1] = (block >> 16) & 0xff;
      saltWithIndex[salt.length + 2] = (block >> 8) & 0xff;
      saltWithIndex[salt.length + 3] = block & 0xff;

      var u = hmac.convert(saltWithIndex).bytes;
      final t = Uint8List.fromList(u);

      for (var iter = 1; iter < iterations; iter++) {
        u = hmac.convert(u).bytes;
        for (var j = 0; j < hashLen; j++) {
          t[j] ^= u[j];
        }
      }

      output.setAll((block - 1) * hashLen, t);
    }

    return Uint8List.sublistView(output, 0, keyLength);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
