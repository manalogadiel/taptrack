import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';
import 'package:taptrack/data/db/app_database.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:uuid/uuid.dart';

/// Repository wrapping TapTrack SQLite queries and attendance business logic.
class TapTrackRepository {
  TapTrackRepository(this.db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase db;
  final Uuid _uuid;
  static final Random _random = Random();

  Database get _db => db.raw;

  Future<Uint8List?> profilePhoto(String accountId) async {
    final photos = await _db.query(
      'profile_photos',
      columns: ['image'],
      where: 'account_id = ?',
      whereArgs: [accountId],
    );
    return photos.isEmpty ? null : photos.single['image'] as Uint8List;
  }

  Future<void> saveProfilePhoto(String accountId, Uint8List image) async {
    await _db.insert('profile_photos', {
      'account_id': accountId,
      'image': image,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static String normalizeUid(String rawUid) {
    final cleaned = rawUid.trim().toUpperCase();
    return cleaned;
  }

  /// Canonical BatStateU SR code: `2412345` and ` 24-12345 ` become `24-12345`.
  static String normalizeSrCode(String raw) {
    final cleaned = raw.trim().toUpperCase().replaceAll(RegExp(r'\s+'), '');
    final match = RegExp(r'^(\d{2})-?(\d{5})$').firstMatch(cleaned);
    return match == null ? cleaned : '${match[1]}-${match[2]}';
  }

  static String hashUid(String uid) =>
      sha256.convert(utf8.encode(normalizeUid(uid))).toString();

  Future<Professor> saveProfessor({
    required String name,
    required String department,
    String? email,
    required String pinHash,
  }) async {
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final id = _uuid.v4();
    await _db.insert('professors', {
      'id': id,
      'name': name.trim(),
      'department': department.trim(),
      'email': email?.trim(),
      'pin_hash': pinHash,
      'sync_status': 'pending',
      'created_at': nowIso,
      'updated_at': nowIso,
    });
    return Professor(
      id: id,
      name: name.trim(),
      department: department.trim(),
      email: email?.trim(),
      pinHash: pinHash,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<Professor?> getActiveProfessor() async {
    final rows = await _db.query(
      'professors',
      where: 'deleted_at IS NULL',
      orderBy: 'created_at ASC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapProfessor(rows.first);
  }

  Future<List<Professor>> listProfessors() async {
    final rows = await _db.query(
      'professors',
      where: 'deleted_at IS NULL',
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(_mapProfessor).toList();
  }

  Future<Professor?> findProfessorById(String id) async {
    final rows = await _db.query(
      'professors',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : _mapProfessor(rows.single);
  }

  Future<void> updateProfessorPin(String id, String hash) async {
    await _db.update(
      'professors',
      {
        'pin_hash': hash,
        'updated_at': DateTime.now().toIso8601String(),
        'sync_status': 'pending',
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Course> createCourse({
    required String professorId,
    required String code,
    required String section,
    required String title,
    FolderColorToken? colorToken,
    int graceMinutes = 15,
    String? joinCode,
  }) async {
    if (await findCourseByCodeSection(professorId, code, section) != null) {
      throw StateError('${code.trim()} ${section.trim()} already exists.');
    }
    final existingCount =
        Sqflite.firstIntValue(
          await _db.rawQuery(
            'SELECT COUNT(*) FROM courses WHERE professor_id = ? AND deleted_at IS NULL',
            [professorId],
          ),
        ) ??
        0;
    final resolvedToken =
        colorToken ??
        FolderColorToken.values[existingCount % FolderColorToken.values.length];
    final resolvedJoin = joinCode ?? _generateJoinCode();
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final id = _uuid.v4();

    await _db.insert('courses', {
      'id': id,
      'professor_id': professorId,
      'code': code.trim(),
      'section': section.trim(),
      'title': title.trim(),
      'color_token': resolvedToken.dbValue,
      'join_code': resolvedJoin,
      'grace_minutes': graceMinutes,
      'sync_status': 'pending',
      'created_at': nowIso,
      'updated_at': nowIso,
    });

    return Course(
      id: id,
      professorId: professorId,
      code: code.trim(),
      section: section.trim(),
      title: title.trim(),
      colorToken: resolvedToken,
      joinCode: resolvedJoin,
      graceMinutes: graceMinutes,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<List<Course>> listCoursesByProfessor(String professorId) async {
    final rows = await _db.query(
      'courses',
      where: 'professor_id = ? AND deleted_at IS NULL',
      whereArgs: [professorId],
      orderBy: 'created_at ASC',
    );
    return rows.map(_mapCourse).toList();
  }

  Future<List<CourseFolderSummary>> listCourseFolderSummaries(
    String professorId,
  ) async {
    final rows = await _db.rawQuery(
      '''
      SELECT c.*,
        (SELECT COUNT(*) FROM sessions s
         WHERE s.course_id = c.id AND s.deleted_at IS NULL AND s.closed_at IS NOT NULL) AS pdf_count,
        (SELECT COUNT(*) FROM enrollments e
         WHERE e.course_id = c.id AND e.deleted_at IS NULL) AS enrolled_count
      FROM courses c
      WHERE c.professor_id = ? AND c.deleted_at IS NULL
      ORDER BY c.created_at ASC
    ''',
      [professorId],
    );

    return rows
        .map(
          (row) => CourseFolderSummary(
            course: _mapCourse(row),
            pdfCount: (row['pdf_count'] as int?) ?? 0,
            enrolledCount: (row['enrolled_count'] as int?) ?? 0,
          ),
        )
        .toList();
  }

  Future<Course?> findCourseById(String courseId) async {
    final rows = await _db.query(
      'courses',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [courseId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapCourse(rows.first);
  }

  Future<Course?> findCourseByCodeSection(
    String professorId,
    String code,
    String section,
  ) async {
    final rows = await _db.query(
      'courses',
      where: 'professor_id = ? AND LOWER(code) = LOWER(?) AND LOWER(section) = LOWER(?) AND deleted_at IS NULL',
      whereArgs: [professorId, code.trim(), section.trim()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapCourse(rows.first);
  }

  Future<ScheduleItem> addSchedule({
    required String courseId,
    required int dayOfWeek,
    required String startTime,
    required String endTime,
    required String room,
  }) async {
    if (endTime.compareTo(startTime) <= 0) {
      throw StateError('End time must be after the start time.');
    }
    final clash = await _db.query(
      'schedules',
      columns: ['id'],
      where:
          'course_id = ? AND day_of_week = ? AND start_time < ? AND end_time > ? AND deleted_at IS NULL',
      whereArgs: [courseId, dayOfWeek, endTime, startTime],
      limit: 1,
    );
    if (clash.isNotEmpty) {
      throw StateError('This class already meets at that time.');
    }
    final now = DateTime.now();
    final nowIso = now.toIso8601String();
    final id = _uuid.v4();
    await _db.insert('schedules', {
      'id': id,
      'course_id': courseId,
      'day_of_week': dayOfWeek,
      'start_time': startTime,
      'end_time': endTime,
      'room': room.trim(),
      'sync_status': 'pending',
      'created_at': nowIso,
      'updated_at': nowIso,
    });

    final course = await findCourseById(courseId);
    return ScheduleItem(
      id: id,
      courseId: courseId,
      dayOfWeek: dayOfWeek,
      startTime: startTime,
      endTime: endTime,
      room: room.trim(),
      courseCode: course?.code,
      courseSection: course?.section,
      courseTitle: course?.title,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> deleteSchedule(String scheduleId) async {
    final nowIso = DateTime.now().toIso8601String();
    await _db.update(
      'schedules',
      {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
      where: 'id = ?',
      whereArgs: [scheduleId],
    );
  }

  /// Soft-deletes a course folder with its schedule and sessions.
  Future<void> deleteCourse(String courseId) => _db.transaction((txn) async {
    final nowIso = DateTime.now().toIso8601String();
    final values = {
      'deleted_at': nowIso,
      'updated_at': nowIso,
      'sync_status': 'pending',
    };
    for (final table in ['schedules', 'sessions', 'enrollments']) {
      await txn.update(
        table,
        values,
        where: 'course_id = ? AND deleted_at IS NULL',
        whereArgs: [courseId],
      );
    }
    await txn.update('courses', values, where: 'id = ?', whereArgs: [courseId]);
  });

  /// Removes a saved account from this phone. A professor's folders go with
  /// it; a student's record stays on any roster but stops being an account.
  Future<void> deleteAccount(AppRole role, String id) async {
    if (role == AppRole.professor) {
      for (final course in await listCoursesByProfessor(id)) {
        await deleteCourse(course.id);
      }
      final nowIso = DateTime.now().toIso8601String();
      await _db.update(
        'professors',
        {'deleted_at': nowIso, 'updated_at': nowIso, 'sync_status': 'pending'},
        where: 'id = ?',
        whereArgs: [id],
      );
    } else {
      await _db.update(
        'students',
        {'local_account': 0},
        where: 'id = ?',
        whereArgs: [id],
      );
      await clearStudentScheduleCache(id);
      await _db.delete('student_schedules', where: 'student_id = ?', whereArgs: [id]);
    }
    await _db.delete('profile_photos', where: 'account_id = ?', whereArgs: [id]);
  }

  Future<void> saveSchedules(String courseId, List<ScheduleItem> items) async {
    final nowIso = DateTime.now().toIso8601String();
    await _db.transaction((txn) async {
      await txn.update(
        'schedules',
        {'deleted_at': nowIso, 'updated_at': nowIso},
        where: 'course_id = ? AND deleted_at IS NULL',
        whereArgs: [courseId],
      );
      for (final item in items) {
        await txn.insert('schedules', {
          'id': item.id.isEmpty ? _uuid.v4() : item.id,
          'course_id': courseId,
          'day_of_week': item.dayOfWeek,
          'start_time': item.startTime,
          'end_time': item.endTime,
          'room': item.room,
          'sync_status': 'pending',
          'created_at': nowIso,
          'updated_at': nowIso,
        });
      }
    });
  }

  Future<List<ScheduleItem>> listSchedulesForDay(
    String professorId,
    int dayOfWeek,
  ) async {
    final rows = await _db.rawQuery(
      '''
      SELECT sch.*, c.code AS course_code, c.section AS course_section, c.title AS course_title
      FROM schedules sch
      INNER JOIN courses c ON c.id = sch.course_id
      WHERE c.professor_id = ?
        AND sch.day_of_week = ?
        AND sch.deleted_at IS NULL
        AND c.deleted_at IS NULL
      ORDER BY sch.start_time ASC
    ''',
      [professorId, dayOfWeek],
    );

    return rows.map(_mapSchedule).toList();
  }

  Future<List<ScheduleItem>> listAllSchedules(String professorId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT sch.*, c.code AS course_code, c.section AS course_section, c.title AS course_title
      FROM schedules sch
      INNER JOIN courses c ON c.id = sch.course_id
      WHERE c.professor_id = ?
        AND sch.deleted_at IS NULL
        AND c.deleted_at IS NULL
      ORDER BY sch.day_of_week ASC, sch.start_time ASC
    ''',
      [professorId],
    );

    return rows.map(_mapSchedule).toList();
  }

  Future<int> importSchedielItems(
    String professorId,
    List<SchedielDraft> drafts,
  ) async {
    var imported = 0;
    for (final draft in drafts) {
      var course = await findCourseByCodeSection(
        professorId,
        draft.courseCode,
        draft.section,
      );
      course ??= await createCourse(
        professorId: professorId,
        code: draft.courseCode,
        section: draft.section,
        title: draft.courseTitle,
      );

      final dup = await _db.query(
        'schedules',
        where: 'course_id = ? AND day_of_week = ? AND start_time = ? AND deleted_at IS NULL',
        whereArgs: [course.id, draft.dayOfWeek, draft.startTime],
        limit: 1,
      );
      if (dup.isEmpty) {
        try {
          await addSchedule(
            courseId: course.id,
            dayOfWeek: draft.dayOfWeek,
            startTime: draft.startTime,
            endTime: draft.endTime,
            room: draft.room,
          );
          imported++;
        } on StateError {
          // Overlaps an existing slot of the same class; keep the original.
        }
      }
    }
    return imported;
  }

  Future<SessionRecord> startSession(
    String courseId, {
    DateTime? startedAt,
    int? lateCutoffMinutes,
  }) async {
    final course = await findCourseById(courseId);
    if (course == null) {
      throw StateError('Course $courseId not found.');
    }
    final now = startedAt ?? DateTime.now();
    final nowIso = now.toIso8601String();
    final id = _uuid.v4();
    var cutoff = lateCutoffMinutes ?? course.graceMinutes;
    if (lateCutoffMinutes == null) {
      // Opened before class: the grace period starts at the scheduled time.
      final classStart = await _upcomingClassStart(courseId, now);
      if (classStart != null) cutoff += classStart.difference(now).inMinutes;
    }

    await _db.insert('sessions', {
      'id': id,
      'course_id': courseId,
      'started_at': nowIso,
      'late_cutoff_minutes': cutoff,
      'sync_status': 'pending',
      'created_at': nowIso,
      'updated_at': nowIso,
    });

    return SessionRecord(
      id: id,
      courseId: courseId,
      startedAt: now,
      lateCutoffMinutes: cutoff,
      createdAt: now,
      updatedAt: now,
    );
  }

  /// Resumes today's open session, or retires a stale one and starts fresh,
  /// so taps never land on a session left open from an earlier day.
  Future<SessionRecord> resumeOrStartSession(
    String courseId, {
    DateTime? now,
  }) async {
    final at = now ?? DateTime.now();
    final open = await getOpenSessionForCourse(courseId);
    if (open != null) {
      final s = open.startedAt;
      if (s.year == at.year && s.month == at.month && s.day == at.day) {
        return open;
      }
      final last = Sqflite.firstIntValue(
        await _db.rawQuery(
          'SELECT COUNT(*) FROM attendance_logs WHERE session_id = ? AND deleted_at IS NULL',
          [open.id],
        ),
      );
      if ((last ?? 0) == 0) {
        final nowIso = at.toIso8601String();
        await _db.update(
          'sessions',
          {
            'deleted_at': nowIso,
            'updated_at': nowIso,
            'sync_status': 'pending',
          },
          where: 'id = ?',
          whereArgs: [open.id],
        );
      } else {
        final rows = await _db.rawQuery(
          'SELECT MAX(tapped_at) AS last FROM attendance_logs WHERE session_id = ? AND deleted_at IS NULL',
          [open.id],
        );
        await closeSession(
          open.id,
          closedAt: DateTime.parse(rows.single['last'] as String),
        );
      }
    }
    return startSession(courseId, startedAt: at);
  }

  Future<DateTime?> _upcomingClassStart(String courseId, DateTime now) async {
    final rows = await _db.query(
      'schedules',
      columns: ['start_time'],
      where: 'course_id = ? AND day_of_week = ? AND deleted_at IS NULL',
      whereArgs: [courseId, now.weekday],
    );
    DateTime? best;
    for (final row in rows) {
      final parts = (row['start_time'] as String).split(':');
      if (parts.length != 2) continue;
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h == null || m == null) continue;
      final start = DateTime(now.year, now.month, now.day, h, m);
      final lead = start.difference(now);
      if (lead > Duration.zero &&
          lead <= const Duration(hours: 1) &&
          (best == null || start.isBefore(best))) {
        best = start;
      }
    }
    return best;
  }

  Future<SessionRecord?> getSession(String sessionId) async {
    final rows = await _db.query(
      'sessions',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [sessionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapSession(rows.first);
  }

  Future<SessionRecord?> getOpenSessionForCourse(String courseId) async {
    final rows = await _db.query(
      'sessions',
      where: 'course_id = ? AND closed_at IS NULL AND deleted_at IS NULL',
      whereArgs: [courseId],
      orderBy: 'started_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapSession(rows.first);
  }

  Future<TapResult> recordNfcTap({
    required String sessionId,
    required String rawUid,
    DateTime? at,
  }) async {
    final session = await getSession(sessionId);
    if (session == null) {
      throw StateError('Session $sessionId not found.');
    }
    if (session.closedAt != null) throw StateError('Session closed');
    final uid = normalizeUid(rawUid);
    final tapTime = at ?? DateTime.now();

    final student = await findStudentByUid(uid);
    if (student == null) {
      return TapResult(
        status: TapStatus.unregisteredCard,
        nfcUid: uid,
        tappedAt: tapTime,
      );
    }

    final enrolled = await _isEnrolled(session.courseId, student.id);
    if (!enrolled) {
      return TapResult(
        status: TapStatus.unregisteredNeedsEnroll,
        student: student,
        nfcUid: uid,
        tappedAt: tapTime,
      );
    }

    return _insertAttendanceForStudent(
      session: session,
      student: student,
      method: CheckInMethod.nfc,
      tapTime: tapTime,
      nfcUid: uid,
    );
  }

  Future<TapResult> enrollAndCheckIn({
    required String sessionId,
    required String courseId,
    required String studentId,
    CheckInMethod method = CheckInMethod.nfc,
    DateTime? at,
  }) async {
    final session = await getSession(sessionId);
    if (session == null) {
      throw StateError('Session $sessionId not found.');
    }
    if (!session.isOpen || session.courseId != courseId) {
      throw StateError('Session or course unavailable');
    }
    final studentRows = await _db.query(
      'students',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [studentId],
      limit: 1,
    );
    if (studentRows.isEmpty) {
      throw StateError('Student $studentId not found.');
    }
    final student = _mapStudent(studentRows.first);
    return _insertAttendanceForStudent(
      session: session,
      enroll: true,
      student: student,
      method: method,
      tapTime: at ?? DateTime.now(),
      nfcUid: student.nfcUid,
    );
  }

  Future<TapResult> registerAndCheckInNfc({
    required String sessionId,
    required String courseId,
    required String nfcUid,
    required String srCode,
    required String fullName,
    required String program,
    DateTime? at,
    String section = '',
    StudentName? nameParts,
  }) async {
    final session = await getSession(sessionId);
    if (session == null) {
      throw StateError('Session $sessionId not found.');
    }
    if (!session.isOpen || session.courseId != courseId) {
      throw StateError('Session or course unavailable');
    }
    final normalizedUid = normalizeUid(nfcUid);
    srCode = normalizeSrCode(srCode);
    final tapTime = at ?? DateTime.now();
    final existing = await findStudentBySrCode(srCode);
    if (existing?.nfcUid != null && existing!.nfcUid != normalizedUid) {
      throw StateError('$srCode is already linked to another ID card.');
    }
    final student = section.trim().isNotEmpty
        ? await registerSchoolId(
            srCode: srCode,
            fullName: fullName,
            nameParts: nameParts,
            program: program,
            section: section,
            nfcUid: normalizedUid,
          )
        : await _upsertStudent(
            srCode: srCode,
            fullName: fullName.trim(),
            program: program.trim(),
            nfcUid: normalizedUid,
            now: tapTime,
          );
    return _insertAttendanceForStudent(
      session: session,
      enroll: true,
      student: student,
      method: CheckInMethod.nfc,
      tapTime: tapTime,
      nfcUid: normalizedUid,
    );
  }

  Future<TapResult> recordQrCheckIn({
    required String sessionId,
    required String courseId,
    required String srCode,
    required String fullName,
    required String program,
    String? nfcUid,
    DateTime? at,
  }) async {
    final session = await getSession(sessionId);
    if (session == null) {
      throw StateError('Session $sessionId not found.');
    }
    if (!session.isOpen || session.courseId != courseId) {
      throw StateError('Session or course unavailable');
    }
    final tapTime = at ?? DateTime.now();
    final student =
        await findStudentBySrCode(srCode) ??
        await _upsertStudent(
          srCode: normalizeSrCode(srCode),
          fullName: fullName.trim(),
          program: program.trim(),
          now: tapTime,
        );
    return _insertAttendanceForStudent(
      session: session,
      enroll: true,
      student: student,
      method: CheckInMethod.qr,
      tapTime: tapTime,
      nfcUid: student.nfcUid,
    );
  }

  Future<TapResult> recordManualCheckIn({
    required String sessionId,
    required String courseId,
    required String srCode,
    required String fullName,
    String program = '',
    AttendanceStatus? statusOverride,
    DateTime? at,
  }) async {
    final session = await getSession(sessionId);
    if (session == null) {
      throw StateError('Session $sessionId not found.');
    }
    if (!session.isOpen || session.courseId != courseId) {
      throw StateError('Session or course unavailable');
    }
    final tapTime = at ?? DateTime.now();
    final code = normalizeSrCode(srCode);
    final student =
        await findStudentBySrCode(code) ??
        await _upsertStudent(
          srCode: code,
          fullName: fullName.trim(),
          program: program.trim(),
          now: tapTime,
        );
    return _insertAttendanceForStudent(
      session: session,
      enroll: true,
      student: student,
      method: CheckInMethod.manual,
      tapTime: tapTime,
      statusOverride: statusOverride,
    );
  }

  Future<void> updateAttendanceStatus(
    String studentId, {
    required String sessionId,
    required AttendanceStatus status,
  }) async {
    final nowIso = DateTime.now().toIso8601String();
    final updated = await _db.update(
      'attendance_logs',
      {
        'status': status.dbValue,
        'updated_at': nowIso,
        'sync_status': 'pending',
      },
      where: 'session_id = ? AND student_id = ? AND deleted_at IS NULL',
      whereArgs: [sessionId, studentId],
    );
    if (updated == 0) {
      await _db.insert('attendance_logs', {
        'id': _uuid.v4(),
        'session_id': sessionId,
        'student_id': studentId,
        'status': status.dbValue,
        'method': CheckInMethod.manual.dbValue,
        'tapped_at': nowIso,
        'sync_status': 'pending',
        'created_at': nowIso,
        'updated_at': nowIso,
      });
    }
  }

  Future<SessionSummary> closeSession(
    String sessionId, {
    DateTime? closedAt,
    String? pdfPath,
  }) async {
    final endIso = (closedAt ?? DateTime.now()).toIso8601String();

    await _db.transaction((txn) async {
      final sessions = await txn.query(
        'sessions',
        where: 'id = ? AND deleted_at IS NULL',
        whereArgs: [sessionId],
      );
      if (sessions.isEmpty) throw StateError('Session not found');
      final session = _mapSession(sessions.single);
      if (!session.isOpen) return;
      final enrolledRows = await txn.query(
        'enrollments',
        columns: ['student_id'],
        where: 'course_id = ? AND deleted_at IS NULL',
        whereArgs: [session.courseId],
      );
      final loggedRows = await txn.query(
        'attendance_logs',
        columns: ['student_id'],
        where: 'session_id = ? AND deleted_at IS NULL',
        whereArgs: [sessionId],
      );
      final loggedIds = loggedRows
          .map((r) => r['student_id'] as String)
          .toSet();

      for (final row in enrolledRows) {
        final sid = row['student_id'] as String;
        if (!loggedIds.contains(sid)) {
          await txn.insert('attendance_logs', {
            'id': _uuid.v4(),
            'session_id': sessionId,
            'student_id': sid,
            'status': AttendanceStatus.absent.dbValue,
            'method': CheckInMethod.manual.dbValue,
            'tapped_at': endIso,
            'sync_status': 'pending',
            'created_at': endIso,
            'updated_at': endIso,
          });
        }
      }

      await txn.update(
        'sessions',
        {
          'closed_at': endIso,
          'pdf_path': ?pdfPath,
          'updated_at': endIso,
          'sync_status': 'pending',
        },
        where: 'id = ?',
        whereArgs: [sessionId],
      );
    });

    final refreshed = (await getSession(sessionId))!;
    final logs = await listSessionLogs(sessionId);

    var present = 0;
    var late = 0;
    var absent = 0;
    for (final entry in logs) {
      switch (entry.log.status) {
        case AttendanceStatus.present:
          present++;
        case AttendanceStatus.late:
          late++;
        case AttendanceStatus.absent:
          absent++;
      }
    }

    return SessionSummary(
      session: refreshed,
      presentCount: present,
      lateCount: late,
      absentCount: absent,
      enrolledCount: logs.length,
    );
  }

  Future<List<SessionRecord>> listSessionsByCourse(String courseId) async {
    final rows = await _db.query(
      'sessions',
      where: 'course_id = ? AND deleted_at IS NULL',
      whereArgs: [courseId],
      orderBy: 'started_at DESC',
    );
    return rows.map(_mapSession).toList();
  }

  /// Present / late / absent totals for every session of [courseId].
  Future<Map<String, ({int present, int late, int absent})>> sessionCounts(
    String courseId,
  ) async {
    final rows = await _db.rawQuery(
      '''
      SELECT l.session_id,
        SUM(CASE WHEN l.status = 'present' THEN 1 ELSE 0 END) AS p,
        SUM(CASE WHEN l.status = 'late' THEN 1 ELSE 0 END) AS l,
        SUM(CASE WHEN l.status = 'absent' THEN 1 ELSE 0 END) AS a
      FROM attendance_logs l
      INNER JOIN sessions s ON s.id = l.session_id
      WHERE s.course_id = ? AND l.deleted_at IS NULL AND s.deleted_at IS NULL
      GROUP BY l.session_id
    ''',
      [courseId],
    );
    return {
      for (final r in rows)
        r['session_id'] as String: (
          present: (r['p'] as int?) ?? 0,
          late: (r['l'] as int?) ?? 0,
          absent: (r['a'] as int?) ?? 0,
        ),
    };
  }

  Future<List<SessionLogView>> listSessionLogs(String sessionId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT l.*, s.id AS s_id, s.sr_code, s.full_name, s.name_parts, s.program, s.section,
             s.nfc_uid, s.nfc_uid_hash, s.created_at AS s_created_at, s.updated_at AS s_updated_at
      FROM attendance_logs l
      INNER JOIN students s ON s.id = l.student_id
      WHERE l.session_id = ? AND l.deleted_at IS NULL AND s.deleted_at IS NULL
      ORDER BY l.tapped_at DESC
    ''',
      [sessionId],
    );

    return rows
        .map(
          (row) => SessionLogView(
            log: AttendanceLog(
              id: row['id'] as String,
              sessionId: row['session_id'] as String,
              studentId: row['student_id'] as String,
              status: AttendanceStatus.fromDb(row['status'] as String),
              method: CheckInMethod.fromDb(row['method'] as String),
              tappedAt: DateTime.parse(row['tapped_at'] as String),
              createdAt: DateTime.parse(row['created_at'] as String),
              updatedAt: DateTime.parse(row['updated_at'] as String),
            ),
            student: Student(
              id: row['s_id'] as String,
              srCode: row['sr_code'] as String,
              fullName: row['full_name'] as String,
              program: row['program'] as String,
              nfcUid: row['nfc_uid'] as String?,
              section: row['section'] as String? ?? '',
              nameParts: _decodeStudentName(row['name_parts'] as String?),
              nfcUidHash: row['nfc_uid_hash'] as String?,
              createdAt: DateTime.parse(row['s_created_at'] as String),
              updatedAt: DateTime.parse(row['s_updated_at'] as String),
            ),
          ),
        )
        .toList();
  }

  Future<List<StoredSessionReport>> listAllClosedSessionsWithCourse(
    String professorId,
  ) async {
    final rows = await _db.rawQuery(
      '''
      SELECT ses.*,
             c.id AS c_id, c.professor_id AS c_prof_id, c.code AS c_code,
             c.section AS c_section, c.title AS c_title, c.color_token AS c_color,
             c.join_code AS c_join, c.grace_minutes AS c_grace,
             c.created_at AS c_created, c.updated_at AS c_updated,
             SUM(CASE WHEN l.status = 'present' THEN 1 ELSE 0 END) AS present_count,
             SUM(CASE WHEN l.status = 'late' THEN 1 ELSE 0 END) AS late_count,
             SUM(CASE WHEN l.status = 'absent' THEN 1 ELSE 0 END) AS absent_count
      FROM sessions ses
      INNER JOIN courses c ON c.id = ses.course_id
      LEFT JOIN attendance_logs l ON l.session_id = ses.id AND l.deleted_at IS NULL
      WHERE c.professor_id = ?
        AND ses.closed_at IS NOT NULL
        AND ses.deleted_at IS NULL
        AND c.deleted_at IS NULL
      GROUP BY ses.id
      ORDER BY ses.closed_at DESC
    ''',
      [professorId],
    );

    return rows
        .map(
          (row) => StoredSessionReport(
            session: _mapSession(row),
            course: Course(
              id: row['c_id'] as String,
              professorId: row['c_prof_id'] as String,
              code: row['c_code'] as String,
              section: row['c_section'] as String,
              title: row['c_title'] as String,
              colorToken: FolderColorToken.fromDb(row['c_color'] as String?),
              joinCode: row['c_join'] as String,
              graceMinutes: (row['c_grace'] as int?) ?? 15,
              createdAt: DateTime.parse(row['c_created'] as String),
              updatedAt: DateTime.parse(row['c_updated'] as String),
            ),
            presentCount: (row['present_count'] as int?) ?? 0,
            lateCount: (row['late_count'] as int?) ?? 0,
            absentCount: (row['absent_count'] as int?) ?? 0,
          ),
        )
        .toList();
  }

  Future<List<Student>> listStudentsByCourse(String courseId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT s.*
      FROM students s
      INNER JOIN enrollments e ON e.student_id = s.id
      WHERE e.course_id = ? AND e.deleted_at IS NULL AND s.deleted_at IS NULL
      ORDER BY s.full_name ASC
    ''',
      [courseId],
    );
    return rows.map(_mapStudent).toList();
  }

  Future<List<CourseOverviewRow>> listTodayOverview({
    required String professorId,
    required DateTime day,
  }) async {
    final daySchedules = await listSchedulesForDay(professorId, day.weekday);
    final datePrefix =
        '${day.year.toString().padLeft(4, '0')}-'
        '${day.month.toString().padLeft(2, '0')}-'
        '${day.day.toString().padLeft(2, '0')}';

    final courses = await listCoursesByProfessor(professorId);
    final courseById = {for (final c in courses) c.id: c};

    final seenCourseIds = <String>{};
    final items = <({Course course, String timeLabel})>[];

    for (final sch in daySchedules) {
      final course = courseById[sch.courseId];
      if (course != null && seenCourseIds.add(course.id)) {
        items.add((course: course, timeLabel: _formatTime12h(sch.startTime)));
      }
    }

    // Include courses with a session today even if not in weekly schedules.
    final todaySessionRows = await _db.rawQuery(
      '''
      SELECT s.course_id, MIN(s.started_at) AS first_start
      FROM sessions s
      INNER JOIN courses c ON c.id = s.course_id
      WHERE c.professor_id = ?
        AND s.started_at LIKE ?
        AND s.deleted_at IS NULL
        AND c.deleted_at IS NULL
      GROUP BY s.course_id
      ORDER BY first_start ASC
    ''',
      [professorId, '$datePrefix%'],
    );

    for (final row in todaySessionRows) {
      final cid = row['course_id'] as String;
      if (seenCourseIds.add(cid)) {
        final course = courseById[cid];
        if (course != null) {
          final started = DateTime.parse(row['first_start'] as String);
          final hhmm =
              '${started.hour.toString().padLeft(2, '0')}:${started.minute.toString().padLeft(2, '0')}';
          items.add((course: course, timeLabel: _formatTime12h(hhmm)));
        }
      }
    }

    final result = <CourseOverviewRow>[];
    for (final entry in items) {
      final sessionRows = await _db.query(
        'sessions',
        where: 'course_id = ? AND started_at LIKE ? AND deleted_at IS NULL',
        whereArgs: [entry.course.id, '$datePrefix%'],
        orderBy: 'started_at DESC',
        limit: 1,
      );

      var present = 0;
      var late = 0;
      var absent = 0;
      if (sessionRows.isNotEmpty) {
        final sid = sessionRows.first['id'] as String;
        final counts = await _db.rawQuery(
          '''
          SELECT status, COUNT(*) AS cnt
          FROM attendance_logs
          WHERE session_id = ? AND deleted_at IS NULL
          GROUP BY status
        ''',
          [sid],
        );
        for (final c in counts) {
          final cnt = (c['cnt'] as int?) ?? 0;
          switch (AttendanceStatus.fromDb(c['status'] as String)) {
            case AttendanceStatus.present:
              present = cnt;
            case AttendanceStatus.late:
              late = cnt;
            case AttendanceStatus.absent:
              absent = cnt;
          }
        }
      }

      result.add(
        CourseOverviewRow(
          courseId: entry.course.id,
          courseCode: entry.course.code,
          section: entry.course.section,
          startTimeLabel: entry.timeLabel,
          presentCount: present,
          lateCount: late,
          absentCount: absent,
        ),
      );
    }
    return result;
  }

  Future<Student?> findStudentByUid(String rawUid) async {
    final uid = normalizeUid(rawUid);
    final rows = await _db.query(
      'students',
      where: '(nfc_uid = ? OR nfc_uid_hash = ?) AND deleted_at IS NULL',
      whereArgs: [uid, hashUid(uid)],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapStudent(rows.first);
  }

  Future<Student?> findStudentBySrCode(String srCode) async {
    final rows = await _db.query(
      'students',
      where: 'LOWER(sr_code) = LOWER(?) AND deleted_at IS NULL',
      whereArgs: [normalizeSrCode(srCode)],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapStudent(rows.first);
  }

  Future<Student?> signInWithSchoolId({
    required String srCode,
    required String nfcUid,
  }) => _db.transaction((txn) async {
    final rows = await txn.query(
      'students',
      where: 'LOWER(sr_code) = LOWER(?) AND UPPER(nfc_uid) = ? AND deleted_at IS NULL',
      whereArgs: [normalizeSrCode(srCode), normalizeUid(nfcUid)],
      limit: 2,
    );
    if (rows.length != 1) return null;
    final student = _mapStudent(rows.single);
    if (rows.single['local_account'] != 1) {
      await txn.update(
        'students',
        {'local_account': 1},
        where: 'id = ?',
        whereArgs: [student.id],
      );
    }
    return student;
  });

  Future<Student> saveLocalStudentProfile({
    required String srCode,
    required String fullName,
    required String program,
    String? nfcUid,
  }) {
    return _upsertStudent(
      srCode: normalizeSrCode(srCode),
      fullName: fullName.trim(),
      program: program.trim(),
      nfcUid: nfcUid != null && nfcUid.trim().isNotEmpty
          ? normalizeUid(nfcUid)
          : null,
    );
  }

  Future<Student> createStudentAccount({
    required String srCode,
    required String fullName,
    required String program,
    required String section,
    StudentName? nameParts,
  }) async {
    final now = DateTime.now().toIso8601String();
    final id = _uuid.v4();
    await _db.insert('students', {
      'id': id,
      'sr_code': normalizeSrCode(srCode),
      'full_name': fullName.trim(),
      if (nameParts != null) 'name_parts': _encodeStudentName(nameParts),
      'program': program.trim(),
      'section': parseStudentSections(section).join(', '),
      'local_account': 1,
      'created_at': now,
      'updated_at': now,
    });
    return (await findStudentById(id))!;
  }

  Future<void> markStudentAccount(String id) async {
    await _db.update(
      'students',
      {'local_account': 1},
      where: 'id = ? AND local_account = 0',
      whereArgs: [id],
    );
  }

  Future<Student?> findStudentById(String id) async {
    final rows = await _db.query(
      'students',
      where: 'id = ? AND deleted_at IS NULL',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : _mapStudent(rows.single);
  }

  Future<List<Student>> listStudents({bool localAccountsOnly = false}) async {
    final rows = await _db.query(
      'students',
      where: localAccountsOnly
          ? 'deleted_at IS NULL AND local_account = 1'
          : 'deleted_at IS NULL',
      orderBy: 'full_name COLLATE NOCASE',
    );
    return rows.map(_mapStudent).toList();
  }

  Future<void> enrollStudents(String courseId, Iterable<String> studentIds) =>
      _db.transaction((txn) async {
        final now = DateTime.now().toIso8601String();
        for (final id in studentIds.toSet()) {
          await _enroll(txn, courseId, id, now);
        }
      });

  Future<void> _enroll(
    DatabaseExecutor db,
    String courseId,
    String id,
    String now,
  ) async {
    await db.rawInsert(
      """
      INSERT INTO enrollments (id, course_id, student_id, created_at, updated_at)
      VALUES (?, ?, ?, ?, ?)
      ON CONFLICT(course_id, student_id) DO UPDATE
        SET deleted_at = NULL, updated_at = excluded.updated_at, sync_status = 'pending'
        WHERE enrollments.deleted_at IS NOT NULL
    """,
      [_uuid.v4(), courseId, id, now, now],
    );
  }

  Future<String?> studentScheduleTag(String id) async {
    final rows = await _db.query(
      'student_schedule_cache',
      columns: ['etag'],
      where: 'student_id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : rows.single['etag'] as String;
  }

  Future<void> saveStudentScheduleCache(
    String id,
    String etag,
    List<ScheduleItem> schedules,
  ) async {
    await _db.insert('student_schedule_cache', {
      'student_id': id,
      'etag': etag,
      'schedules': jsonEncode([
        for (final item in schedules)
          {
            'id': item.id,
            'course_id': item.courseId,
            'course_code': item.courseCode,
            'course_section': item.courseSection,
            'course_title': item.courseTitle,
            'day_of_week': item.dayOfWeek,
            'start_time': item.startTime,
            'end_time': item.endTime,
            'room': item.room,
            'created_at': item.createdAt.toIso8601String(),
            'updated_at': item.updatedAt.toIso8601String(),
          },
      ]),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> clearStudentScheduleCache(String id) async {
    await _db.delete(
      'student_schedule_cache',
      where: 'student_id = ?',
      whereArgs: [id],
    );
  }

  Future<List<ScheduleItem>> listStudentSchedules(String id) async {
    final rows = await _db.rawQuery(
      """
      SELECT sch.*, c.code AS course_code, c.section AS course_section, c.title AS course_title
      FROM enrollments e JOIN courses c ON c.id = e.course_id
      JOIN schedules sch ON sch.course_id = c.id
      WHERE e.student_id = ? AND e.deleted_at IS NULL
        AND c.deleted_at IS NULL AND sch.deleted_at IS NULL
    """,
      [id],
    );
    final cached = await _db.query(
      'student_schedule_cache',
      columns: ['schedules'],
      where: 'student_id = ?',
      whereArgs: [id],
    );
    final Map<(String?, String?, int, String), ScheduleItem> items = {};
    void add(ScheduleItem item) => items.putIfAbsent((
      item.courseCode,
      item.courseSection,
      item.dayOfWeek,
      item.startTime,
    ), () => item);
    if (cached.isNotEmpty) {
      final meetings = jsonDecode(cached.single['schedules'] as String) as List;
      for (final meeting in meetings.cast<Map<String, Object?>>()) {
        add(_mapSchedule(meeting));
      }
    }
    for (final row in rows) {
      add(_mapSchedule(row));
    }
    final imported = await _db.query(
      'student_schedules',
      where: 'student_id = ?',
      whereArgs: [id],
    );
    for (final row in imported) {
      add(_mapSchedule({...row, 'course_id': row['id']}));
    }
    return items.values.toList()..sort((a, b) {
      final day = a.dayOfWeek.compareTo(b.dayOfWeek);
      return day == 0 ? a.startTime.compareTo(b.startTime) : day;
    });
  }

  Future<int> importStudentSchedules(String id, List<SchedielDraft> drafts) =>
      _db.transaction((txn) async {
        final now = DateTime.now().toIso8601String();
        var imported = 0;
        for (final draft in drafts) {
          await txn.insert('student_schedules', {
            'id': _uuid.v4(),
            'student_id': id,
            'course_code': draft.courseCode,
            'course_section': draft.section,
            'course_title': draft.courseTitle,
            'day_of_week': draft.dayOfWeek,
            'start_time': draft.startTime,
            'end_time': draft.endTime,
            'room': draft.room,
            'created_at': now,
            'updated_at': now,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
          final changed = await txn.rawQuery('SELECT changes() AS count');
          imported += changed.single['count'] as int;
        }
        return imported;
      });

  Future<Student> registerSchoolId({
    required String srCode,
    required String fullName,
    required String program,
    required String section,
    required String nfcUid,
    String? courseId,
    String? localAccountId,
    StudentName? nameParts,
    String? remoteRegistrationId,
  }) async {
    final code = normalizeSrCode(srCode);
    final name = fullName.trim();
    final subject = program.trim();
    final group = parseStudentSections(section).join(', ');
    final profileParts = nameParts == null
        ? null
        : _encodeStudentName(nameParts);
    final uid = normalizeUid(nfcUid);
    if ([code, name, subject, group, uid].any((value) => value.isEmpty)) {
      throw const FormatException('Complete student details');
    }
    final now = DateTime.now().toIso8601String();
    return _db.transaction((txn) async {
      if (remoteRegistrationId != null) {
        final installed = await txn.query(
          'pending_registrations',
          columns: ['id'],
          where: "id = ? AND status = 'installed'",
          whereArgs: [remoteRegistrationId],
          limit: 1,
        );
        if (installed.isNotEmpty) {
          final saved = await txn.query(
            'students',
            where: 'nfc_uid = ? AND deleted_at IS NULL',
            whereArgs: [uid],
            limit: 1,
          );
          if (saved.isEmpty) throw StateError('Registration no longer linked');
          return _mapStudent(saved.single);
        }
      }
      final rows = await txn.query(
        'students',
        where: localAccountId == null
            ? 'sr_code = ? OR nfc_uid = ?'
            : 'sr_code = ? OR nfc_uid = ? OR id = ?',
        whereArgs: [code, uid, ?localAccountId],
      );
      final existing = rows.isEmpty ? null : rows.first;
      if (rows.length > 1 ||
          (existing != null &&
              (existing['deleted_at'] != null ||
                  (existing['sr_code'] != code &&
                      localAccountId == null &&
                      (remoteRegistrationId == null ||
                          existing['nfc_uid'] != uid)) ||
                  (existing['nfc_uid'] != null &&
                      existing['nfc_uid'] != uid))) ||
          (localAccountId != null &&
              (existing?['id'] != localAccountId ||
                  existing?['local_account'] != 1))) {
        throw StateError(
          'This ID card or SR code is already registered to another student.',
        );
      }
      final studentId = existing?['id'] as String? ?? _uuid.v4();
      final changed =
          existing == null ||
          existing['nfc_uid'] != uid ||
          existing['sr_code'] != code ||
          existing['full_name'] != name ||
          existing['program'] != subject ||
          existing['section'] != group;
      if ((changed ||
              (profileParts != null &&
                  existing['name_parts'] != profileParts)) &&
          (remoteRegistrationId == null ||
              existing?['local_account'] != 1 ||
              existing?['nfc_uid'] == null)) {
        final values = {
          'sr_code': code,
          'full_name': name,
          if (profileParts != null || existing?['full_name'] != name)
            'name_parts': profileParts,
          'program': subject,
          'section': group,
          'nfc_uid': uid,
          'nfc_uid_hash': hashUid(uid),
          'updated_at': now,
          'sync_status': 'pending',
        };
        if (existing == null) {
          await txn.insert('students', {
            ...values,
            'id': studentId,
            'created_at': now,
          });
        } else {
          await txn.update(
            'students',
            values,
            where: 'id = ?',
            whereArgs: [studentId],
          );
        }
      }
      if ((localAccountId != null && changed) || remoteRegistrationId != null) {
        await txn.insert('pending_registrations', {
          'id': remoteRegistrationId ?? _uuid.v4(),
          'sr_code': code,
          'full_name': name,
          'program': subject,
          'section': group,
          'nfc_uid': uid,
          'status': remoteRegistrationId == null ? 'outbox' : 'installed',
          'sync_status': remoteRegistrationId == null ? 'pending' : 'synced',
          'created_at': now,
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      if (courseId != null) await _enroll(txn, courseId, studentId, now);
      final saved = await txn.query(
        'students',
        where: 'id = ?',
        whereArgs: [studentId],
      );
      return _mapStudent(saved.single);
    });
  }

  Future<bool> _isEnrolled(String courseId, String studentId) async {
    final rows = await _db.query(
      'enrollments',
      columns: ['id'],
      where: 'course_id = ? AND student_id = ? AND deleted_at IS NULL',
      whereArgs: [courseId, studentId],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<Student> _upsertStudent({
    required String srCode,
    required String fullName,
    required String program,
    String? nfcUid,
    DateTime? now,
  }) async {
    final ts = now ?? DateTime.now();
    final tsIso = ts.toIso8601String();
    final existing = await findStudentBySrCode(srCode);
    final hashed = nfcUid != null ? hashUid(nfcUid) : existing?.nfcUidHash;

    if (existing != null) {
      await _db.update(
        'students',
        {
          'full_name': fullName,
          'program': program,
          'nfc_uid': ?nfcUid,
          'nfc_uid_hash': ?hashed,
          'updated_at': tsIso,
          'sync_status': 'pending',
        },
        where: 'id = ?',
        whereArgs: [existing.id],
      );
      return Student(
        id: existing.id,
        srCode: existing.srCode,
        fullName: fullName,
        program: program,
        nfcUid: nfcUid ?? existing.nfcUid,
        nfcUidHash: hashed,
        createdAt: existing.createdAt,
        updatedAt: ts,
      );
    }

    final id = _uuid.v4();
    await _db.insert('students', {
      'id': id,
      'sr_code': srCode,
      'full_name': fullName,
      'program': program,
      'nfc_uid': nfcUid,
      'nfc_uid_hash': hashed,
      'sync_status': 'pending',
      'created_at': tsIso,
      'updated_at': tsIso,
    });

    return Student(
      id: id,
      srCode: srCode,
      fullName: fullName,
      program: program,
      nfcUid: nfcUid,
      nfcUidHash: hashed,
      createdAt: ts,
      updatedAt: ts,
    );
  }

  Future<TapResult> _insertAttendanceForStudent({
    required SessionRecord session,
    required Student student,
    required CheckInMethod method,
    required DateTime tapTime,
    String? nfcUid,
    AttendanceStatus? statusOverride,
    bool enroll = false,
  }) => _db.transaction((txn) async {
    final rows = await txn.query(
      'sessions',
      columns: ['id'],
      where: 'id = ? AND closed_at IS NULL AND deleted_at IS NULL',
      whereArgs: [session.id],
    );
    if (rows.isEmpty) throw StateError('Session closed');
    final existingRows = await txn.query(
      'attendance_logs',
      where: 'session_id = ? AND student_id = ? AND deleted_at IS NULL',
      whereArgs: [session.id, student.id],
      limit: 1,
    );
    if (existingRows.isNotEmpty) {
      final row = existingRows.first;
      return TapResult(
        status: TapStatus.duplicate,
        student: student,
        attendanceStatus: AttendanceStatus.fromDb(row['status'] as String),
        nfcUid: nfcUid ?? student.nfcUid,
        tappedAt: DateTime.parse(row['tapped_at'] as String),
      );
    }

    final cutoff = session.startedAt.add(
      Duration(minutes: session.lateCutoffMinutes),
    );
    final resolvedStatus =
        statusOverride ??
        (tapTime.isAfter(cutoff)
            ? AttendanceStatus.late
            : AttendanceStatus.present);
    final tsIso = tapTime.toIso8601String();

    if (enroll) await _enroll(txn, session.courseId, student.id, tsIso);
    await txn.insert('attendance_logs', {
      'id': _uuid.v4(),
      'session_id': session.id,
      'student_id': student.id,
      'status': resolvedStatus.dbValue,
      'method': method.dbValue,
      'tapped_at': tsIso,
      'sync_status': 'pending',
      'created_at': tsIso,
      'updated_at': tsIso,
    });

    return TapResult(
      status: TapStatus.checkedIn,
      student: student,
      attendanceStatus: resolvedStatus,
      nfcUid: nfcUid ?? student.nfcUid,
      tappedAt: tapTime,
    );
  });

  static String _formatTime12h(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return hhmm;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    final suffix = h >= 12 ? 'PM' : 'AM';
    final displayH = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$displayH:${m.toString().padLeft(2, '0')} $suffix';
  }

  static String _generateJoinCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    return List.generate(6, (_) => chars[_random.nextInt(chars.length)]).join();
  }

  Professor _mapProfessor(Map<String, Object?> row) => Professor(
    id: row['id'] as String,
    name: row['name'] as String,
    department: row['department'] as String,
    email: row['email'] as String?,
    pinHash: row['pin_hash'] as String,
    createdAt: DateTime.parse(row['created_at'] as String),
    updatedAt: DateTime.parse(row['updated_at'] as String),
  );

  Course _mapCourse(Map<String, Object?> row) => Course(
    id: row['id'] as String,
    professorId: row['professor_id'] as String,
    code: row['code'] as String,
    section: row['section'] as String,
    title: row['title'] as String,
    colorToken: FolderColorToken.fromDb(row['color_token'] as String?),
    joinCode: row['join_code'] as String,
    graceMinutes: (row['grace_minutes'] as int?) ?? 15,
    createdAt: DateTime.parse(row['created_at'] as String),
    updatedAt: DateTime.parse(row['updated_at'] as String),
  );

  ScheduleItem _mapSchedule(Map<String, Object?> row) => ScheduleItem(
    id: row['id'] as String,
    courseId: row['course_id'] as String,
    dayOfWeek: row['day_of_week'] as int,
    startTime: row['start_time'] as String,
    endTime: row['end_time'] as String,
    room: row['room'] as String,
    courseCode: row['course_code'] as String?,
    courseSection: row['course_section'] as String?,
    courseTitle: row['course_title'] as String?,
    createdAt: DateTime.parse(row['created_at'] as String),
    updatedAt: DateTime.parse(row['updated_at'] as String),
  );

  String _encodeStudentName(StudentName parts) => jsonEncode({
    'first': parts.first,
    'last': parts.last,
    'middle': parts.middleInitial,
    'suffix': parts.suffix,
  });

  StudentName? _decodeStudentName(String? value) {
    if (value == null) return null;
    final parts = jsonDecode(value) as Map<String, dynamic>;
    return StudentName(
      first: parts['first'] as String,
      last: parts['last'] as String,
      middleInitial: parts['middle'] as String,
      suffix: parts['suffix'] as String,
    );
  }

  Student _mapStudent(Map<String, Object?> row) => Student(
    id: row['id'] as String,
    srCode: row['sr_code'] as String,
    fullName: row['full_name'] as String,
    program: row['program'] as String,
    nfcUid: row['nfc_uid'] as String?,
    section: row['section'] as String? ?? '',
    nameParts: _decodeStudentName(row['name_parts'] as String?),
    nfcUidHash: row['nfc_uid_hash'] as String?,
    createdAt: DateTime.parse(row['created_at'] as String),
    updatedAt: DateTime.parse(row['updated_at'] as String),
  );

  SessionRecord _mapSession(Map<String, Object?> row) => SessionRecord(
    id: row['id'] as String,
    courseId: row['course_id'] as String,
    startedAt: DateTime.parse(row['started_at'] as String),
    closedAt: row['closed_at'] != null
        ? DateTime.parse(row['closed_at'] as String)
        : null,
    lateCutoffMinutes: (row['late_cutoff_minutes'] as int?) ?? 15,
    pdfPath: row['pdf_path'] as String?,
    createdAt: DateTime.parse(row['created_at'] as String),
    updatedAt: DateTime.parse(row['updated_at'] as String),
  );
}
