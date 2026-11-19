import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';
import 'package:nfc_manager/nfc_manager_ios.dart';

/// Formats raw UID bytes into uppercase colon-separated hex (`04:AB:12:34`).
String formatUidBytes(List<int> bytes) {
  return bytes
      .map((b) => (b & 0xFF).toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(':');
}

/// Extracts and normalizes a tag UID from heterogeneous platform tag maps.
String? normalizeTagUid(Map<String, dynamic> tagData) {
  const techKeys = [
    'nfca',
    'mifareclassic',
    'isodep',
    'mifareultralight',
    'nfcb',
    'nfcv',
  ];
  for (final key in techKeys) {
    final section = tagData[key];
    if (section is Map) {
      final rawId = section['identifier'] ?? section['id'];
      if (rawId is List && rawId.isNotEmpty) {
        return formatUidBytes(rawId.cast<int>());
      }
    }
  }

  final directId = tagData['identifier'] ?? tagData['id'];
  if (directId is List && directId.isNotEmpty) {
    return formatUidBytes(directId.cast<int>());
  }
  if (directId is String && directId.trim().isNotEmpty) {
    return directId.trim().toUpperCase();
  }
  return null;
}

/// Suppresses accidental double-scans of the same NFC card within [cooldown].
class NfcCooldownFilter {
  NfcCooldownFilter({
    this.cooldown = const Duration(milliseconds: 1500),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration cooldown;
  final DateTime Function() _clock;
  final Map<String, DateTime> _lastSeen = <String, DateTime>{};

  bool shouldAccept(String rawUid) {
    final uid = rawUid.trim().toUpperCase();
    if (uid.isEmpty) return false;
    final now = _clock();
    final previous = _lastSeen[uid];
    if (previous != null && now.difference(previous) < cooldown) {
      return false;
    }
    _lastSeen[uid] = now;
    return true;
  }

  void clear() => _lastSeen.clear();
}

enum NfcHardwareState { enabled, disabled, unsupported }

abstract class NfcScannerService {
  Future<NfcHardwareState> hardwareState();
  Future<bool> isAvailable() async =>
      await hardwareState() == NfcHardwareState.enabled;
  Future<void> startListening(void Function(String uid) onUid);
  Future<void> stopListening();
  Future<void> updateIosAlertMessage(String message) async {}
  Future<void> waitForCameraRelease() async {}
}

/// Read-only hardware NFC listener powered by `nfc_manager`.
class AndroidNfcService extends NfcScannerService {
  AndroidNfcService({NfcCooldownFilter? cooldownFilter})
    : _cooldown = cooldownFilter ?? NfcCooldownFilter();

  final NfcCooldownFilter _cooldown;
  bool _active = false;
  bool _wantListening = false;
  void Function(String uid)? _activeOnUid;

  @override
  Future<NfcHardwareState> hardwareState() async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return NfcHardwareState.unsupported;
    }
    try {
      return switch (await NfcManager.instance.checkAvailability()) {
        NfcAvailability.enabled => NfcHardwareState.enabled,
        NfcAvailability.disabled => NfcHardwareState.disabled,
        NfcAvailability.unsupported => NfcHardwareState.unsupported,
      };
    } catch (_) {
      return NfcHardwareState.unsupported;
    }
  }

  @override
  Future<void> waitForCameraRelease() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    const channel = MethodChannel('dev.taptrack.taptrack/nfc');
    try {
      await channel.invokeMethod<void>('waitForCameraRelease');
    } on MissingPluginException {
      // The native camera bridge is unavailable in some build environments.
    } on PlatformException {
      // Attempt to restore the reader even if camera availability is unknown.
    }
  }

  Future<void> _operation = Future.value();

  Future<void> _serialize(Future<void> Function() operation) {
    final next = _operation.then((_) => operation());
    _operation = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  @override
  Future<void> startListening(void Function(String uid) onUid) =>
      _serialize(() async {
        _activeOnUid = onUid;
        _wantListening = true;
        if (_active || !await isAvailable()) return;
        _cooldown.clear();
        await NfcManager.instance.startSession(
          pollingOptions: const {NfcPollingOption.iso14443},
          alertMessageIos: 'Hold ID card near the top of your iPhone.',
          invalidateAfterFirstReadIos: false,
          onSessionErrorIos: (error) {
            _active = false;
            final cb = _activeOnUid;
            if (_wantListening &&
                cb != null &&
                error.code ==
                    NfcReaderErrorCodeIos
                        .readerSessionInvalidationErrorSessionTimeout) {
              Future<void>.delayed(const Duration(milliseconds: 350), () {
                if (_wantListening && !_active && _activeOnUid == cb) {
                  unawaited(startListening(cb));
                }
              });
            }
          },
          onDiscovered: (tag) {
            final uid = _extractTagUid(tag);
            if (uid != null && _cooldown.shouldAccept(uid)) onUid(uid);
          },
        );
        _active = true;
      });

  @override
  Future<void> updateIosAlertMessage(String message) async {
    if (!_active || kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      await NfcManagerIos.instance.tagSessionSetAlertMessage(
        alertMessage: message,
      );
    } catch (_) {
      // Session may have just closed between the read and the UI update.
    }
  }

  @override
  Future<void> stopListening() => _serialize(() async {
    _wantListening = false;
    _activeOnUid = null;
    if (!_active) return;
    _active = false;
    try {
      await NfcManager.instance.stopSession();
    } catch (_) {
      // The OS can close a foreground session before the route exits.
    }
  });

  String? _extractTagUid(NfcTag tag) {
    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidTag = NfcTagAndroid.from(tag);
      if (androidTag != null && androidTag.id.isNotEmpty) {
        return formatUidBytes(androidTag.id);
      }
      final nfcA = NfcAAndroid.from(tag);
      if (nfcA != null && nfcA.tag.id.isNotEmpty) {
        return formatUidBytes(nfcA.tag.id);
      }
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final mifare = MiFareIos.from(tag);
      if (mifare != null && mifare.identifier.isNotEmpty) {
        return formatUidBytes(mifare.identifier);
      }
      final iso7816 = Iso7816Ios.from(tag);
      if (iso7816 != null && iso7816.identifier.isNotEmpty) {
        return formatUidBytes(iso7816.identifier);
      }
      final iso15693 = Iso15693Ios.from(tag);
      if (iso15693 != null && iso15693.identifier.isNotEmpty) {
        return formatUidBytes(iso15693.identifier);
      }
      final felica = FeliCaIos.from(tag);
      if (felica != null && felica.currentIDm.isNotEmpty) {
        return formatUidBytes(felica.currentIDm);
      }
    }
    return null;
  }
}

/// Deterministic in-memory NFC test double for simulators and widget tests.
class MockNfcService extends NfcScannerService {
  MockNfcService({
    NfcCooldownFilter? cooldownFilter,
    this.available = true,
    this.state,
  }) : _cooldown = cooldownFilter ?? NfcCooldownFilter();

  final NfcCooldownFilter _cooldown;
  final bool available;
  final NfcHardwareState? state;
  void Function(String uid)? _listener;

  @override
  Future<NfcHardwareState> hardwareState() async =>
      state ??
      (available ? NfcHardwareState.enabled : NfcHardwareState.unsupported);

  @override
  Future<void> startListening(void Function(String uid) onUid) async {
    if (!await isAvailable()) return;
    _cooldown.clear();
    _listener = onUid;
  }

  @override
  Future<void> stopListening() async {
    _listener = null;
  }

  void emitTap(String rawUid) {
    final callback = _listener;
    if (callback == null) return;
    final uid = rawUid.trim().toUpperCase();
    if (_cooldown.shouldAccept(uid)) {
      callback(uid);
    }
  }
}
