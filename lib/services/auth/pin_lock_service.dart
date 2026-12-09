import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/models/models.dart';

/// Storage abstraction so auth preferences can use secure storage or test doubles.
abstract class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class InMemoryKeyValueStore implements KeyValueStore {
  final Map<String, String> _values = <String, String>{};

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async {
    _values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _values.remove(key);
  }
}

class SecureKeyValueStore implements KeyValueStore {
  SecureKeyValueStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Manages local professor 4-digit PIN lock and active profile role state.
class PinLockService {
  PinLockService({KeyValueStore? store})
    : _store = store ?? SecureKeyValueStore();

  static const _pinHashKey = 'taptrack.professor.pin_hash';
  static const _legacyMigrated = 'taptrack.auth.v2_migrated';
  static const _activeRoleKey = 'taptrack.active.role';
  static const _activeProfileIdKey = 'taptrack.active.profile_id';

  final KeyValueStore _store;

  Future<void> migrateLegacyPin(
    Future<void> Function(String hash) install,
  ) async {
    if (await _store.read(_legacyMigrated) == '1') return;
    final hash = await _store.read(_pinHashKey);
    if (hash != null && hash.isNotEmpty) await install(hash);
    await _store.write(_legacyMigrated, '1');
  }

  Future<bool> hasPin() async {
    final stored = await _store.read(_pinHashKey);
    return stored != null && stored.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    final hashed = PinHasher.hashPin(pin);
    await _store.write(_pinHashKey, hashed);
  }

  Future<bool> verifyPin(String pin) async {
    final stored = await _store.read(_pinHashKey);
    if (stored == null || stored.isEmpty) return false;
    return PinHasher.verifyPin(pin, stored);
  }

  Future<void> clearPin() => _store.delete(_pinHashKey);

  static const _failuresKey = 'taptrack.pin.failures';
  static const _lockedUntilKey = 'taptrack.pin.locked_until';

  /// Time left before another PIN attempt is allowed.
  Future<Duration> pinLockRemaining({DateTime? now}) async {
    final raw = await _store.read(_lockedUntilKey);
    final until = raw == null ? null : DateTime.tryParse(raw);
    if (until == null) return Duration.zero;
    final left = until.difference(now ?? DateTime.now());
    return left.isNegative ? Duration.zero : left;
  }

  /// After 5 wrong PINs, waits 30 s, doubling per further miss (max 15 min),
  /// so a 4-digit PIN can't be brute-forced by hand.
  Future<void> recordPinFailure({DateTime? now}) async {
    final failures =
        (int.tryParse(await _store.read(_failuresKey) ?? '') ?? 0) + 1;
    await _store.write(_failuresKey, '$failures');
    if (failures < 5) return;
    final seconds = (30 * (1 << (failures - 5).clamp(0, 5))).clamp(30, 900);
    await _store.write(
      _lockedUntilKey,
      (now ?? DateTime.now()).add(Duration(seconds: seconds)).toIso8601String(),
    );
  }

  Future<void> clearPinFailures() async {
    await _store.delete(_failuresKey);
    await _store.delete(_lockedUntilKey);
  }

  Future<void> setActiveRole(AppRole role) =>
      _store.write(_activeRoleKey, role.storageValue);

  Future<AppRole?> getActiveRole() async {
    final raw = await _store.read(_activeRoleKey);
    return AppRole.fromStorage(raw);
  }

  Future<void> setActiveProfileId(String id) =>
      _store.write(_activeProfileIdKey, id);

  Future<String?> getActiveProfileId() => _store.read(_activeProfileIdKey);

  Future<void> clearSessionState() => logoutSessionOnly();

  Future<void> activateProfile(AppRole role, String id) async {
    await logoutSessionOnly();
    await setActiveProfileId(id);
    await setActiveRole(role);
  }

  Future<void> logoutSessionOnly() async {
    await _store.delete(_activeRoleKey);
    await _store.delete(_activeProfileIdKey);
  }
}
