import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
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
  awaitingGoogleSignIn,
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
    this.googleSignIn = const bool.fromEnvironment('TAPTRACK_GOOGLE_SIGN_IN'),
  }) : _storage = storage ?? SecureKeyValueStore(),
       hostedEndpoint = hostedEndpoint.trim().isEmpty
           ? null
           : _parseEndpoint(hostedEndpoint);

  final TapTrackRepository repository;
  final Uri? hostedEndpoint;
  final KeyValueStore _storage;
  final bool googleSignIn;
  bool get usesGoogleSignIn => googleSignIn && hostedEndpoint != null;

  String _key(String profile) => 'taptrack.registration.sync.$profile';
  String _pendingKey(String profile) => '${_key(profile)}.google';

  Future<Uri> beginGoogleSignIn(String profile, AppRole role) async {
    final endpoint = hostedEndpoint;
    if (!usesGoogleSignIn || endpoint == null) {
      throw StateError('Google sign-in is unavailable');
    }
    final random = Random.secure();
    final token = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final hash = sha256.convert(utf8.encode(token)).toString();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final response = await _request(
        client,
        null,
        'POST',
        endpoint.replace(path: '/${role.name}/device'),
        null,
        extraHeaders: {'X-TapTrack-Sign-In': hash},
      );
      if (response.status != 201) {
        throw const FormatException('Google sign-in is unavailable');
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final ticket = body['ticket'] as String;
      final parts = ticket.split('.');
      if (parts.length != 4 ||
          parts.first != role.name ||
          parts[1] != hash ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(parts.last)) {
        throw const FormatException('Invalid sign-in ticket');
      }
      await _storage.write(
        _pendingKey(profile),
        jsonEncode({
          'url': endpoint.toString(),
          'token': token,
          'role': role.name,
          'expires': int.parse(parts[2]),
        }),
      );
      return endpoint.replace(
        path: '/${role.name}/sign-in',
        queryParameters: {'ticket': ticket},
      );
    } finally {
      client.close(force: true);
    }
  }

  Future<bool> _completeGoogleSignIn(
    HttpClient client,
    String profile,
    AppRole role,
    bool Function() isCurrent,
  ) async {
    final pending = await _storage.read(_pendingKey(profile));
    if (pending == null || !isCurrent()) return false;
    final saved = jsonDecode(pending) as Map<String, dynamic>;
    final hosted = hostedEndpoint!;
    if (saved['url'] != hosted.toString() || saved['role'] != role.name) {
      return false;
    }
    final candidate = CloudRegistrationConnection(
      hosted.toString(),
      saved['token'] as String,
    );
    final response = await _request(
      client,
      candidate,
      'GET',
      hosted.replace(path: '/${role.name}/session'),
      null,
    );
    if (!isCurrent() || await _storage.read(_pendingKey(profile)) != pending) {
      return false;
    }
    if (response.status == 200) {
      await configure(profile, candidate);
      await _storage.delete(_pendingKey(profile));
      return false;
    }
    if (response.status != 401) {
      throw const FormatException('Sign-in check failed');
    }
    if ((saved['expires'] as int) >
        DateTime.now().millisecondsSinceEpoch ~/ 1000) {
      return true;
    }
    await _storage.delete(_pendingKey(profile));
    return false;
  }

  Future<CloudRegistrationConnection?> connection(String profile) async {
    final raw = await _storage.read(_key(profile));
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
    return _storage.write(
      _key(profile),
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
      final awaitingSignIn =
          usesGoogleSignIn &&
          await _completeGoogleSignIn(client, profile, role, isCurrent);
      final settings = await connection(profile);
      if (settings == null) {
        return awaitingSignIn
            ? RegistrationSyncResult.awaitingGoogleSignIn
            : RegistrationSyncResult.unconfigured;
      }
      final bool hasConflicts;
      if (role == AppRole.student) {
        hasConflicts = await _push(client, settings, profile, isCurrent);
      } else {
        final received = await _pull(client, settings, profile, isCurrent);
        hasConflicts = received.conflicts;
        if (isCurrent()) onDownloaded?.call(received.count);
      }
      return hasConflicts
          ? RegistrationSyncResult.needsAttention
          : RegistrationSyncResult.synced;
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
    bool Function() isCurrent,
  ) async {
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
        settings.endpoint,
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

  Future<({bool conflicts, int count})> _pull(
    HttpClient client,
    CloudRegistrationConnection settings,
    String profile,
    bool Function() isCurrent,
  ) async {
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
      if (response.status != 200) throw const FormatException();
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final rows = body['registrations'] as List;
      for (final row in rows.cast<Map<String, dynamic>>()) {
        if (!isCurrent()) return (conflicts: conflicts, count: count);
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
    return (conflicts: conflicts, count: count);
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
    CloudRegistrationConnection? settings,
    String method,
    Uri url,
    Map<String, Object?>? payload, {
    Map<String, String> extraHeaders = const {},
  }) async {
    final request = await client
        .openUrl(method, url)
        .timeout(const Duration(seconds: 8));
    request.followRedirects = false;
    if (settings != null) {
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${settings.token}',
      );
    }
    extraHeaders.forEach(request.headers.set);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (payload != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(payload));
    }
    final response = await request.close().timeout(const Duration(seconds: 8));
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
