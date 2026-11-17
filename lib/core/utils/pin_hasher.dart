import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Salted SHA-256 helper for 4-digit professor mode PINs.
class PinHasher {
  static final RegExp _pinPattern = RegExp(r'^\d{4}$');
  static final Random _random = Random.secure();

  /// Validates a 4-digit PIN and returns a `<salt>:<hex-digest>` string.
  static String hashPin(String pin, {String? salt}) {
    if (!_pinPattern.hasMatch(pin)) {
      throw ArgumentError.value(pin, 'pin', 'PIN must be exactly 4 digits.');
    }
    final resolvedSalt = (salt != null && salt.isNotEmpty)
        ? salt
        : _generateSalt();
    final digest = sha256.convert(utf8.encode('$resolvedSalt:$pin')).toString();
    return '$resolvedSalt:$digest';
  }

  /// Verifies a plaintext 4-digit PIN against a stored `<salt>:<hex-digest>`.
  static bool verifyPin(String pin, String storedHash) {
    if (!_pinPattern.hasMatch(pin)) return false;
    final parts = storedHash.split(':');
    if (parts.length != 2 || parts[0].isEmpty || parts[1].isEmpty) {
      return false;
    }
    final candidate = sha256.convert(utf8.encode('${parts[0]}:$pin')).toString();
    return _constantTimeEquals(candidate, parts[1]);
  }

  static String _generateSalt() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}
