import 'package:flutter_test/flutter_test.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/schedule/schediel_import_parser.dart';

void main() {
  test('locks PIN entry after five misses and clears on success', () async {
    final pins = PinLockService(store: InMemoryKeyValueStore());
    final now = DateTime(2026, 12, 9, 8);
    for (var i = 0; i < 4; i++) {
      await pins.recordPinFailure(now: now);
    }
    expect(await pins.pinLockRemaining(now: now), Duration.zero);
    await pins.recordPinFailure(now: now);
    expect(await pins.pinLockRemaining(now: now), const Duration(seconds: 30));
    await pins.clearPinFailures();
    expect(await pins.pinLockRemaining(now: now), Duration.zero);
  });

  test('schedule import skips slots without times and reads AM/PM', () {
    final result = SchedielImportParser.parse(
      '[{"courseCode":"CS 1","day":"Mon"},'
      '{"courseCode":"CS 2","day":"Tue","startTime":"1:30 PM","endTime":"3:00 PM"}]',
    );
    expect(result.skippedCount, 1);
    expect(result.items.single.startTime, '13:30');
    expect(result.items.single.endTime, '15:00');
  });
}
