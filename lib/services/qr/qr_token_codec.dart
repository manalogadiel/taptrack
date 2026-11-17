import 'dart:convert';

import 'package:crypto/crypto.dart';

class QrStudentPayload {
  const QrStudentPayload({
    required this.srCode,
    required this.fullName,
    required this.program,
    this.nfcUid,
    required this.bucket,
  });

  final String srCode;
  final String fullName;
  final String program;
  final String? nfcUid;
  final int bucket;
}

/// Encodes and verifies short-lived HMAC-SHA256 Digital ID QR payloads.
class QrTokenCodec {
  // Stage 1 offline secret salted per student ID rotation (replaced by per-term server key in Stage 2).
  static const String _offlineHmacKey = 'taptrack-bsu-offline-id-v1';

  static int _epochBucket(DateTime time) =>
      time.toUtc().millisecondsSinceEpoch ~/ 30000;

  static String _sign({
    required String srCode,
    required String fullName,
    required String program,
    String? nfcUid,
    required int bucket,
  }) {
    final canonical = '$srCode|$fullName|$program|${nfcUid ?? ''}|$bucket';
    final hmac = Hmac(sha256, utf8.encode(_offlineHmacKey));
    return hmac.convert(utf8.encode(canonical)).toString();
  }

  static String encode({
    required String srCode,
    required String fullName,
    required String program,
    String? nfcUid,
    DateTime? now,
  }) {
    final bucket = _epochBucket(now ?? DateTime.now());
    final cleanSr = srCode.trim();
    final cleanName = fullName.trim();
    final cleanProgram = program.trim();
    final cleanUid = nfcUid?.trim().toUpperCase();
    final sig = _sign(
      srCode: cleanSr,
      fullName: cleanName,
      program: cleanProgram,
      nfcUid: cleanUid,
      bucket: bucket,
    );

    return jsonEncode({
      'sr': cleanSr,
      'name': cleanName,
      'prog': cleanProgram,
      'uid': ?cleanUid,
      'ts': bucket,
      'sig': sig,
    });
  }

  static QrStudentPayload? verify(String rawJson, {DateTime? now}) {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) return null;

      final sr = decoded['sr'];
      final name = decoded['name'];
      final prog = decoded['prog'];
      final ts = decoded['ts'];
      final sig = decoded['sig'];
      final uid = decoded['uid'];

      if (sr is! String ||
          name is! String ||
          prog is! String ||
          ts is! int ||
          sig is! String) {
        return null;
      }

      final currentBucket = _epochBucket(now ?? DateTime.now());
      if ((currentBucket - ts).abs() > 1) {
        return null;
      }

      final cleanUid = uid is String ? uid.trim().toUpperCase() : null;
      final expected = _sign(
        srCode: sr,
        fullName: name,
        program: prog,
        nfcUid: cleanUid,
        bucket: ts,
      );
      if (!_constantTimeEquals(expected, sig)) {
        return null;
      }

      return QrStudentPayload(
        srCode: sr,
        fullName: name,
        program: prog,
        nfcUid: cleanUid,
        bucket: ts,
      );
    } catch (_) {
      return null;
    }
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
