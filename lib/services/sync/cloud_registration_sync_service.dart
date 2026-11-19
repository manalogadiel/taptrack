import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';

class CloudRegistrationConnection {
  CloudRegistrationConnection(String url, String token)
    : endpoint = _parseEndpoint(url),
      token = token.trim() {
    if (this.token.length < 32 ||
        !RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(this.token)) {
      throw const FormatException('Invalid sync settings');
    }
  }

  final Uri endpoint;
  final String token;
}

Uri _parseEndpoint(String url) {
  final endpoint = Uri.parse(url.trim());
  if (endpoint.scheme != 'https' ||
      endpoint.host.isEmpty ||
      endpoint.userInfo.isNotEmpty ||
      endpoint.hasQuery ||
      endpoint.hasFragment) {
    throw const FormatException('Invalid registration endpoint');
  }
  return endpoint;
}

enum RegistrationSyncResult {
  unconfigured,
  awaitingApproval,
  accessRevoked,
  retryLater,
  synced,
  offline,
  needsAttention,
}

class CloudRegistrationSyncService {
  CloudRegistrationSyncService(
    this.repository, {
    KeyValueStore? storage,
    String hostedEndpoint = const String.fromEnvironment(
      'TAPTRACK_REGISTRATION_URL',
    ),
    this.deviceRegistration = const bool.fromEnvironment(
      'TAPTRACK_DEVICE_REGISTRATION',
    ),
  }) : _storage = storage ?? SecureKeyValueStore(),
       hostedEndpoint = hostedEndpoint.trim().isEmpty
           ? null
           : _parseEndpoint(hostedEndpoint);

  final TapTrackRepository repository;
  final Uri? hostedEndpoint;
  final KeyValueStore _storage;
  final bool deviceRegistration;
  bool get usesDeviceRegistration =>
      deviceRegistration && hostedEndpoint != null;

  String _key(String profile) => 'taptrack.registration.sync.$profile';
  String _deviceKey(String profile) => 'taptrack.registration.device.$profile';

  Future<CloudRegistrationConnection> _createDeviceConnection(
    String profile,
  ) async {
    final existing = await _readConnection(_deviceKey(profile));
    if (existing != null) return existing;
    final endpoint = hostedEndpoint!;
    final random = Random.secure();
    final secret = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final connection = CloudRegistrationConnection(endpoint.toString(), secret);
    await _writeConnection(_deviceKey(profile), connection);
    return connection;
  }

  Future<void> requestProfessorAccess(String profile, String name) async {
    if (!usesDeviceRegistration) {
      throw StateError('Device approval is unavailable');
    }
    final settings = await _createDeviceConnection(profile);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final response = await _request(
        client,
        settings,
        'POST',
        settings.endpoint.replace(path: '/professor/devices'),
        {'name': name.trim()},
      );
      if (response.status != 200 &&
          response.status != 201 &&
          response.status != 403) {
        throw const FormatException('Could not request professor access');
      }
    } finally {
      client.close(force: true);
    }
  }

  Future<CloudRegistrationConnection?> connection(String profile) =>
      _readConnection(_key(profile));

  Future<CloudRegistrationConnection?> _readConnection(String key) async {
    final raw = await _storage.read(key);
    if (raw == null) return null;
    final saved = jsonDecode(raw) as Map<String, dynamic>;
    final connection = CloudRegistrationConnection(
      saved['url'] as String,
      saved['token'] as String,
    );
    // Reuse credentials only for the endpoint they were saved against.
    final hosted = hostedEndpoint;
    return hosted == null || connection.endpoint == hosted ? connection : null;
  }

  Future<void> configure(
    String profile,
    CloudRegistrationConnection? connection,
  ) {
    if (connection == null) return _storage.delete(_key(profile));
    final hosted = hostedEndpoint;
    if (hosted != null && connection.endpoint != hosted) {
      throw const FormatException('Use the hosted registration endpoint');
    }
    return _writeConnection(_key(profile), connection);
  }

  Future<void> _writeConnection(
    String key,
    CloudRegistrationConnection connection,
  ) {
    return _storage.write(
      key,
      jsonEncode({
        'url': connection.endpoint.toString(),
        'token': connection.token,
      }),
    );
  }

  Future<RegistrationSyncResult> sync({
    required AppRole role,
    required String profile,
    required bool Function() isCurrent,
    void Function(int)? onDownloaded,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      var device = usesDeviceRegistration
          ? await _readConnection(_deviceKey(profile))
          : null;
      final existing = device == null ? await connection(profile) : null;
      if (role == AppRole.student &&
          usesDeviceRegistration &&
          device == null &&
          existing == null &&
          isCurrent()) {
        final student = await repository.findStudentById(profile);
        if (student?.nfcUid != null && isCurrent()) {
          device = await _createDeviceConnection(profile);
        }
      }
      final settings = device ?? existing;
      if (settings == null || !isCurrent()) {
        return RegistrationSyncResult.unconfigured;
      }
      final bool hasConflicts;
      if (role == AppRole.student) {
        hasConflicts = await _push(
          client,
          settings,
          profile,
          isCurrent,
          useDevice: device != null,
        );
      } else {
        final received = await _pull(
          client,
          settings,
          profile,
          isCurrent,
          useDevice: device != null,
        );
        if (received.blocked != null) return received.blocked!;
        hasConflicts = received.conflicts;
        if (isCurrent()) onDownloaded?.call(received.count);
      }
      return hasConflicts
          ? RegistrationSyncResult.needsAttention
          : RegistrationSyncResult.synced;
    } on _RegistrationRateLimited {
      return RegistrationSyncResult.retryLater;
    } on SocketException {
      return RegistrationSyncResult.offline;
    } on TimeoutException {
      return RegistrationSyncResult.offline;
    } on HttpException {
      return RegistrationSyncResult.offline;
    } catch (_) {
      return RegistrationSyncResult.needsAttention;
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _push(
    HttpClient client,
    CloudRegistrationConnection settings,
    String profile,
    bool Function() isCurrent, {
    required bool useDevice,
  }) async {
    final student = await repository.findStudentById(profile);
    if (student == null) return false;
    final database = repository.db.raw;
    final rows = await database.query(
      'pending_registrations',
      columns: ['id', 'sr_code', 'full_name', 'program', 'section', 'nfc_uid'],
      where: "sr_code = ? AND status = 'outbox' AND sync_status = 'pending'",
      whereArgs: [student.srCode],
      orderBy: 'created_at, rowid',
    );
    var conflicts = false;
    for (final row in rows) {
      if (!isCurrent()) break;
      final response = await _request(
        client,
        settings,
        'POST',
        useDevice
            ? settings.endpoint.replace(path: '/student/registrations')
            : settings.endpoint,
        row,
      );
      if (response.status == 409) {
        conflicts = true;
        await database.update(
          'pending_registrations',
          {'sync_status': 'conflict'},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
        continue;
      }
      if (response.status != 200 && response.status != 201) {
        throw const FormatException();
      }
      await database.update(
        'pending_registrations',
        {'sync_status': 'synced'},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    final unresolved = await database.query(
      'pending_registrations',
      columns: ['id'],
      where: "sr_code = ? AND status = 'outbox' AND sync_status = 'conflict'",
      whereArgs: [student.srCode],
      limit: 1,
    );
    return conflicts || unresolved.isNotEmpty;
  }

  Future<({bool conflicts, int count, RegistrationSyncResult? blocked})> _pull(
    HttpClient client,
    CloudRegistrationConnection settings,
    String profile,
    bool Function() isCurrent, {
    required bool useDevice,
  }) async {
    // Namespace the checkpoint by server and access token, without persisting the
    // credential in SQLite or accidentally mixing cohorts after a configuration change.
    final key =
        '${_key(profile)}.changesCursor.${TapTrackRepository.hashUid('${settings.endpoint}|${settings.token}')}';
    var cursor = int.tryParse(await _storage.read(key) ?? '') ?? 0;
    var conflicts = false;
    var count = 0;
    for (var page = 0; page < 10 && isCurrent(); page++) {
      final url = settings.endpoint.replace(
        queryParameters: {'after': '$cursor', 'feed': 'changes'},
      );
      final response = await _request(client, settings, 'GET', url, null);
      if (useDevice && response.status == 202) {
        return (
          conflicts: false,
          count: 0,
          blocked: RegistrationSyncResult.awaitingApproval,
        );
      }
      if (useDevice && response.status == 403) {
        return (
          conflicts: false,
          count: 0,
          blocked: RegistrationSyncResult.accessRevoked,
        );
      }
      if (response.status != 200) throw const FormatException();
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final rows = body['registrations'] as List;
      for (final row in rows.cast<Map<String, dynamic>>()) {
        if (!isCurrent()) {
          return (conflicts: conflicts, count: count, blocked: null);
        }
        try {
          await repository.registerSchoolId(
            remoteRegistrationId: _field(row, 'id', 80),
            srCode: _field(row, 'sr_code', 40),
            fullName: _field(row, 'full_name', 100),
            program: _field(row, 'program', 100),
            section: _field(row, 'section', 100),
            nfcUid: _field(row, 'nfc_uid', 60),
          );
          count++;
        } on StateError {
          conflicts = true;
        }
      }
      final next = body['next'] as int;
      if (next < cursor || (next == cursor && body['more'] == true)) {
        throw const FormatException();
      }
      if (next != cursor) {
        cursor = next;
        await _storage.write(key, '$cursor');
      }
      if (body['more'] != true) break;
    }
    return (conflicts: conflicts, count: count, blocked: null);
  }

  String _field(Map<String, dynamic> row, String key, int max) {
    final value = row[key] as String;
    if (value.trim().isEmpty || value.length > max) {
      throw const FormatException();
    }
    return value;
  }

  Future<({int status, String body})> _request(
    HttpClient client,
    CloudRegistrationConnection settings,
    String method,
    Uri url,
    Map<String, Object?>? payload,
  ) async {
    final request = await client
        .openUrl(method, url)
        .timeout(const Duration(seconds: 8));
    request.followRedirects = false;
    request.headers.set(
      HttpHeaders.authorizationHeader,
      'Bearer ${settings.token}',
    );
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (payload != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(payload));
    }
    final response = await request.close().timeout(const Duration(seconds: 8));
    if (response.statusCode == 429) throw const _RegistrationRateLimited();
    if (response.statusCode >= 500) {
      throw const HttpException('Sync unavailable');
    }
    final bytes = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 8))) {
      bytes.addAll(chunk);
      if (bytes.length > 256 * 1024) throw const FormatException();
    }
    return (status: response.statusCode, body: utf8.decode(bytes));
  }
}

class _RegistrationRateLimited implements Exception {
  const _RegistrationRateLimited();
}
