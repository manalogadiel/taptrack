import 'dart:async';

import 'package:flutter/foundation.dart';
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
  const techKeys = ['nfca', 'mifareclassic', 'isodep', 'mifareultralight', 'nfcb', 'nfcv'];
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

abstract class NfcScannerService {
  Future<bool> isAvailable();
  Future<void> startListening(void Function(String uid) onUid);
  Future<void> stopListening();
}

/// Read-only hardware NFC listener powered by `nfc_manager`.
class AndroidNfcService implements NfcScannerService {
  AndroidNfcService({NfcCooldownFilter? cooldownFilter})
    : _cooldown = cooldownFilter ?? NfcCooldownFilter();

  final NfcCooldownFilter _cooldown;
  bool _active = false;

  @override
  Future<bool> isAvailable() async {
    try {
      final status = await NfcManager.instance.checkAvailability();
      return status == NfcAvailability.enabled;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> startListening(void Function(String uid) onUid) async {
    if (_active) return;
    final available = await isAvailable();
    if (!available) return;

    _active = true;
    await NfcManager.instance.startSession(
      pollingOptions: const {NfcPollingOption.iso14443},
      onDiscovered: (tag) {
        final uid = _extractTagUid(tag);
        if (uid != null && _cooldown.shouldAccept(uid)) {
          onUid(uid);
        }
      },
    );
  }

  @override
  Future<void> stopListening() async {
    if (!_active) return;
    _active = false;
    try {
      await NfcManager.instance.stopSession();
    } catch (_) {
      // Safe no-op if the OS already closed the foreground reader session.
    }
  }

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
    }
    return null;
  }
}

/// Deterministic in-memory NFC test double for simulators and widget tests.
class MockNfcService implements NfcScannerService {
  MockNfcService({NfcCooldownFilter? cooldownFilter, this.available = true})
    : _cooldown = cooldownFilter ?? NfcCooldownFilter();

  final NfcCooldownFilter _cooldown;
  final bool available;
  void Function(String uid)? _listener;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<void> startListening(void Function(String uid) onUid) async {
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
