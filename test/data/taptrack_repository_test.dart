import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:taptrack/data/db/app_database.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('AppDatabase & TapTrackRepository', () {
    late AppDatabase db;
    late TapTrackRepository repo;

    setUp(() async {
      db = await AppDatabase.openInMemory();
      repo = TapTrackRepository(db);
    });

    tearDown(() async {
      await db.close();
    });

    test('creates all 8 sync-ready tables and rejects duplicate enrollment', () async {
      final tables = await db.raw.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final names = tables.map((r) => r['name'] as String).toSet();

      expect(
        names,
        containsAll([
          'professors',
          'courses',
          'schedules',
          'students',
          'enrollments',
          'sessions',
          'attendance_logs',
          'pending_registrations',
        ]),
      );

      final prof = await repo.saveProfessor(
        name: 'Prof. Elena Santos',
        department: 'CICS',
        pinHash: 'salt:hash',
      );
      final course = await repo.createCourse(
        professorId: prof.id,
        code: 'CS 3103',
        section: 'Sec A',
        title: 'Operating Systems',
        colorToken: FolderColorToken.cobalt,
      );

      final now = DateTime.now().toIso8601String();
      await db.raw.insert('students', {
        'id': 'stu-1',
        'sr_code': '24-10001',
        'full_name': 'Juan A. Dela Cruz',
        'program': 'BS Computer Science',
        'nfc_uid': '04:AB:12:34',
        'nfc_uid_hash': 'hash-1',
        'sync_status': 'pending',
        'created_at': now,
        'updated_at': now,
      });

      await db.raw.insert('enrollments', {
        'id': 'enr-1',
        'course_id': course.id,
        'student_id': 'stu-1',
        'sync_status': 'pending',
        'created_at': now,
        'updated_at': now,
      });

      await expectLater(
        db.raw.insert('enrollments', {
          'id': 'enr-2',
          'course_id': course.id,
          'student_id': 'stu-1',
          'sync_status': 'pending',
          'created_at': now,
          'updated_at': now,
        }),
        throwsA(isA<DatabaseException>()),
      );
    });

    test('handles Day 1 NFC registration, duplicate tap, late cutoff, and closeSession', () async {
      final prof = await repo.saveProfessor(
        name: 'Prof. Elena Santos',
        department: 'CICS',
        pinHash: 'salt:hash',
      );
      final course = await repo.createCourse(
        professorId: prof.id,
        code: 'CS 3103',
        section: 'Sec A',
        title: 'Operating Systems',
        colorToken: FolderColorToken.cobalt,
        graceMinutes: 15,
      );

      final start = DateTime(2026, 11, 18, 8, 30);
      final session = await repo.startSession(
        course.id,
        startedAt: start,
      );

      // Unregistered NFC card prompts registration
      final firstTap = await repo.recordNfcTap(
        sessionId: session.id,
        rawUid: '04:AA:BB:CC',
        at: start.add(const Duration(minutes: 2)),
      );
      expect(firstTap.status, TapStatus.unregisteredCard);

      // Register + check-in immediately
      final registeredTap = await repo.registerAndCheckInNfc(
        sessionId: session.id,
        courseId: course.id,
        nfcUid: '04:AA:BB:CC',
        srCode: '24-10001',
        fullName: 'Juan A. Dela Cruz',
        program: 'BS Computer Science',
        at: start.add(const Duration(minutes: 3)),
      );
      expect(registeredTap.status, TapStatus.checkedIn);
      expect(registeredTap.attendanceStatus, AttendanceStatus.present);

      // Duplicate tap on same session returns duplicate without duplicating row
      final dupTap = await repo.recordNfcTap(
        sessionId: session.id,
        rawUid: '04:AA:BB:CC',
        at: start.add(const Duration(minutes: 4)),
      );
      expect(dupTap.status, TapStatus.duplicate);

      // Second student registered past grace window -> Late
      final lateTap = await repo.registerAndCheckInNfc(
        sessionId: session.id,
        courseId: course.id,
        nfcUid: '04:DD:EE:FF',
        srCode: '24-10002',
        fullName: 'Maria Clara',
        program: 'BS Computer Science',
        at: start.add(const Duration(minutes: 16)),
      );
      expect(lateTap.status, TapStatus.checkedIn);
      expect(lateTap.attendanceStatus, AttendanceStatus.late);

      // Third student enrolled in roster who never taps -> marked Absent on closeSession
      final secondCourseSession = await repo.createCourse(
        professorId: prof.id,
        code: 'IT 2201',
        section: 'Sec B',
        title: 'Networking',
        colorToken: FolderColorToken.coral,
      );
      final lateStudent = lateTap.student!;
      expect(secondCourseSession.code, 'IT 2201');

      final enrolledNeverTapped = await repo.registerAndCheckInNfc(
        sessionId: session.id,
        courseId: course.id,
        nfcUid: '04:99:88:77',
        srCode: '24-10003',
        fullName: 'Jose Rizal',
        program: 'BS Computer Science',
        at: start.add(const Duration(minutes: 5)),
      );
      await repo.updateAttendanceStatus(
        enrolledNeverTapped.student!.id,
        sessionId: session.id,
        status: AttendanceStatus.absent,
      );

      // Enroll a 4th student without checking in before closing
      final extraNow = start.toIso8601String();
      await db.raw.insert('students', {
        'id': 'stu-4',
        'sr_code': '24-10004',
        'full_name': 'Andres Bonifacio',
        'program': 'BS Computer Science',
        'sync_status': 'pending',
        'created_at': extraNow,
        'updated_at': extraNow,
      });
      await db.raw.insert('enrollments', {
        'id': 'enr-4',
        'course_id': course.id,
        'student_id': 'stu-4',
        'sync_status': 'pending',
        'created_at': extraNow,
        'updated_at': extraNow,
      });

      final summary = await repo.closeSession(
        session.id,
        closedAt: start.add(const Duration(hours: 1)),
        pdfPath: '/tmp/session.pdf',
      );
      expect(summary.presentCount, 1);
      expect(summary.lateCount, 1);
      expect(summary.absentCount, 2);
      expect(summary.enrolledCount, 4);

      // Cross-course tap recognizes existing student needing enrollment in IT 2201
      final sessionB = await repo.startSession(secondCourseSession.id, startedAt: start);
      final crossTap = await repo.recordNfcTap(
        sessionId: sessionB.id,
        rawUid: '04:DD:EE:FF',
        at: start.add(const Duration(minutes: 2)),
      );
      expect(crossTap.status, TapStatus.unregisteredNeedsEnroll);
      expect(crossTap.student?.id, lateStudent.id);

      final enrolledNow = await repo.enrollAndCheckIn(
        sessionId: sessionB.id,
        courseId: secondCourseSession.id,
        studentId: lateStudent.id,
        at: start.add(const Duration(minutes: 3)),
      );
      expect(enrolledNow.status, TapStatus.checkedIn);
      expect(enrolledNow.attendanceStatus, AttendanceStatus.present);
    });

    test('imports Schediel items and returns multi-row Today Overview', () async {
      final prof = await repo.saveProfessor(
        name: 'Prof. Elena Santos',
        department: 'CICS',
        pinHash: 'salt:hash',
      );

      await repo.importSchedielItems(prof.id, const [
        SchedielDraft(
          courseCode: 'CS 3103',
          section: 'Sec A',
          courseTitle: 'Operating Systems',
          dayOfWeek: DateTime.wednesday,
          startTime: '08:30',
          endTime: '10:00',
          room: 'Lab 304',
        ),
        SchedielDraft(
          courseCode: 'IT 2201',
          section: 'Sec B',
          courseTitle: 'Networking',
          dayOfWeek: DateTime.wednesday,
          startTime: '13:30',
          endTime: '15:00',
          room: 'Rm 202',
        ),
      ]);

      final courses = await repo.listCoursesByProfessor(prof.id);
      expect(courses.length, 2);

      final cs3103 = courses.firstWhere((c) => c.code == 'CS 3103');
      final it2201 = courses.firstWhere((c) => c.code == 'IT 2201');

      final wednesdayMorning = DateTime(2026, 11, 18, 8, 35); // Wednesday
      final s1 = await repo.startSession(cs3103.id, startedAt: wednesdayMorning);
      await repo.registerAndCheckInNfc(
        sessionId: s1.id,
        courseId: cs3103.id,
        nfcUid: '04:01:02:03',
        srCode: '24-20001',
        fullName: 'Student One',
        program: 'BSCS',
        at: wednesdayMorning,
      );

      final s2 = await repo.startSession(it2201.id, startedAt: wednesdayMorning);
      await repo.registerAndCheckInNfc(
        sessionId: s2.id,
        courseId: it2201.id,
        nfcUid: '04:01:02:04',
        srCode: '24-20002',
        fullName: 'Student Two',
        program: 'BSIT',
        at: wednesdayMorning.add(const Duration(minutes: 20)),
      );

      final overview = await repo.listTodayOverview(
        professorId: prof.id,
        day: wednesdayMorning,
      );
      expect(overview.length, 2);
      expect(overview[0].courseCode, 'CS 3103');
      expect(overview[0].presentCount, 1);
      expect(overview[1].courseCode, 'IT 2201');
      expect(overview[1].lateCount, 1);
    });
  });
}
