import 'package:flutter_test/flutter_test.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';

void main() {
  group('PinHasher', () {
    test('rejects invalid PIN formats', () {
      expect(() => PinHasher.hashPin(''), throwsArgumentError);
      expect(() => PinHasher.hashPin('123'), throwsArgumentError);
      expect(() => PinHasher.hashPin('12345'), throwsArgumentError);
      expect(() => PinHasher.hashPin('12ab'), throwsArgumentError);
    });

    test('produces salted hashes and verifies matching PIN', () {
      final hashA = PinHasher.hashPin('1234');
      final hashB = PinHasher.hashPin('1234');

      expect(hashA, isNot(equals(hashB)));
      expect(hashA.contains(':'), isTrue);
      expect(PinHasher.verifyPin('1234', hashA), isTrue);
      expect(PinHasher.verifyPin('1234', hashB), isTrue);
      expect(PinHasher.verifyPin('9999', hashA), isFalse);
      expect(PinHasher.verifyPin('123', hashA), isFalse);
      expect(PinHasher.verifyPin('1234', 'malformed-hash'), isFalse);
    });

    test('supports deterministic salt for reproducible vectors', () {
      final hash = PinHasher.hashPin('4321', salt: 'fixed_salt');
      expect(hash, startsWith('fixed_salt:'));
      expect(PinHasher.verifyPin('4321', hash), isTrue);
    });
  });

  group('PinLockService', () {
    test('stores hashed PIN, active role, and active profile id', () async {
      final service = PinLockService(store: InMemoryKeyValueStore());

      expect(await service.hasPin(), isFalse);
      expect(await service.getActiveRole(), isNull);
      expect(await service.getActiveProfileId(), isNull);

      await service.setPin('2468');
      expect(await service.hasPin(), isTrue);
      expect(await service.verifyPin('2468'), isTrue);
      expect(await service.verifyPin('0000'), isFalse);

      await service.setActiveRole(AppRole.professor);
      await service.setActiveProfileId('prof-1');

      expect(await service.getActiveRole(), AppRole.professor);
      expect(await service.getActiveProfileId(), 'prof-1');

      await service.clearPin();
      expect(await service.hasPin(), isFalse);
    });
  });
}
