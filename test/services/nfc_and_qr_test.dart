import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/services/qr/qr_token_codec.dart';

void main() {
  group('NFC UID normalization & cooldown', () {
    test('normalizeTagUid extracts colon-separated uppercase hex from tag maps', () {
      expect(
        normalizeTagUid({
          'nfca': {
            'identifier': [0x04, 0xab, 0x12, 0x0f],
          },
        }),
        '04:AB:12:0F',
      );
      expect(
        normalizeTagUid({
          'mifareclassic': {
            'identifier': [0xde, 0xad, 0xbe, 0xef],
          },
        }),
        'DE:AD:BE:EF',
      );
      expect(
        normalizeTagUid({'id': [0x01, 0x02, 0x03]}),
        '01:02:03',
      );
      expect(normalizeTagUid({}), isNull);
    });

    test('NfcCooldownFilter debounces repeated same-UID taps within 1.5s', () {
      var now = DateTime(2026, 11, 18, 9, 0, 0);
      final filter = NfcCooldownFilter(
        cooldown: const Duration(milliseconds: 1500),
        clock: () => now,
      );

      expect(filter.shouldAccept('04:AA:BB:CC'), isTrue);
      now = now.add(const Duration(milliseconds: 800));
      expect(filter.shouldAccept('04:AA:BB:CC'), isFalse);
      // Different card accepted immediately
      expect(filter.shouldAccept('04:11:22:33'), isTrue);

      now = now.add(const Duration(milliseconds: 700)); // 1500ms total since 1st tap
      expect(filter.shouldAccept('04:AA:BB:CC'), isTrue);
    });

    test('MockNfcService emits taps through cooldown until stopped', () async {
      var now = DateTime(2026, 11, 18, 9, 0, 0);
      final service = MockNfcService(
        cooldownFilter: NfcCooldownFilter(
          cooldown: const Duration(milliseconds: 1500),
          clock: () => now,
        ),
      );
      final seen = <String>[];
      final sub = StreamController<String>();
      sub.stream.listen(seen.add);

      await service.startListening(sub.add);
      service.emitTap('04:aa:11:22');
      service.emitTap('04:aa:11:22'); // suppressed within 1.5s
      now = now.add(const Duration(seconds: 2));
      service.emitTap('04:aa:11:22');

      await service.stopListening();
      service.emitTap('04:bb:33:44'); // suppressed after stop

      await Future<void>.delayed(Duration.zero);
      await sub.close();

      expect(seen, ['04:AA:11:22', '04:AA:11:22']);
    });
  });

  group('QrTokenCodec', () {
    test('encodes and verifies tokens within +/-1 30s bucket', () {
      final t0 = DateTime.utc(2026, 11, 18, 9, 0, 10); // bucket N
      final raw = QrTokenCodec.encode(
        srCode: '24-10001',
        fullName: 'Juan A. Dela Cruz',
        program: 'BS Computer Science',
        nfcUid: '04:AB:12:34',
        now: t0,
      );

      final verifiedSame = QrTokenCodec.verify(raw, now: t0);
      expect(verifiedSame, isNotNull);
      expect(verifiedSame!.srCode, '24-10001');
      expect(verifiedSame.fullName, 'Juan A. Dela Cruz');
      expect(verifiedSame.program, 'BS Computer Science');
      expect(verifiedSame.nfcUid, '04:AB:12:34');

      // 30s later (bucket N+1) still accepted
      final verifiedNextBucket = QrTokenCodec.verify(
        raw,
        now: t0.add(const Duration(seconds: 30)),
      );
      expect(verifiedNextBucket, isNotNull);

      // 70s later (bucket N+2 or N+3) rejected
      final expired = QrTokenCodec.verify(
        raw,
        now: t0.add(const Duration(seconds: 75)),
      );
      expect(expired, isNull);
    });

    test('rejects tampered payloads and invalid JSON', () {
      final t0 = DateTime.utc(2026, 11, 18, 9, 0, 10);
      final raw = QrTokenCodec.encode(
        srCode: '24-10001',
        fullName: 'Juan A. Dela Cruz',
        program: 'BS Computer Science',
        now: t0,
      );

      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      decoded['sr'] = '24-99999';
      expect(QrTokenCodec.verify(jsonEncode(decoded), now: t0), isNull);
      expect(QrTokenCodec.verify('not-json', now: t0), isNull);
    });
  });
}
