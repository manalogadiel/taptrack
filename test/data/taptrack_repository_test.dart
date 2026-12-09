import 'dart:io';
import 'dart:typed_data';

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

  test(
    'upgrades a v1 SQLite file and preserves student and pending rows',
    () async {
      final originalPath = await databaseFactory.getDatabasesPath();
      final directory = await Directory.systemTemp.createTemp(
        'taptrack-migration-',
      );
      await databaseFactory.setDatabasesPath(directory.path);
      addTearDown(() async {
        await databaseFactory.setDatabasesPath(originalPath);
        await databaseFactory.deleteDatabase('${directory.path}/legacy.db');
        await directory.delete();
      });
      final v1 = await databaseFactory.openDatabase(
        '${directory.path}/legacy.db',
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute(
              'CREATE TABLE students (id TEXT PRIMARY KEY, sr_code TEXT, nfc_uid TEXT, deleted_at TEXT)',
            );
            await db.execute(
              'CREATE TABLE pending_registrations (id TEXT PRIMARY KEY, sr_code TEXT)',
            );
            await db.execute('CREATE TABLE enrollments (student_id TEXT)');
            await db.execute('CREATE TABLE attendance_logs (student_id TEXT)');
            await db.insert('students', {'id': 'demo', 'sr_code': '00-00000'});
            await db.insert('students', {
              'id': 'student',
              'sr_code': '24-10000',
            });
            await db.insert('pending_registrations', {
              'id': 'pending',
              'sr_code': '24-10000',
            });
          },
        ),
      );
      await v1.close();

      final migrated = await AppDatabase.openDefault(fileName: 'legacy.db');
      try {
        expect(await migrated.raw.getVersion(), 6);
        final students = await migrated.raw.query('students');
        final student = students.singleWhere((row) => row['id'] == 'student');
        final demo = students.singleWhere((row) => row['id'] == 'demo');
        expect(demo, containsPair('local_account', 1));
        expect(student, containsPair('sr_code', '24-10000'));
        expect(student, containsPair('section', ''));
        expect(student, containsPair('local_account', 0));
        expect(
          (await migrated.raw.query('pending_registrations')).single,
          containsPair('section', ''),
        );
        expect(await migrated.raw.query('student_schedules'), isEmpty);
        final repo = TapTrackRepository(migrated);
        final photo = Uint8List.fromList([1, 2, 3]);
        await repo.saveProfilePhoto('demo', photo);
        expect(await repo.profilePhoto('demo'), photo);
        expect(await repo.profilePhoto('student'), isNull);
      } finally {
        await migrated.close();
      }
    },
  );

  test('restores the hidden Stage 1 demo after the v2 upgrade', () async {
    final originalPath = await databaseFactory.getDatabasesPath();
    final directory = await Directory.systemTemp.createTemp(
      'taptrack-v2-upgrade-',
    );
    await databaseFactory.setDatabasesPath(directory.path);
    addTearDown(() async {
      await databaseFactory.setDatabasesPath(originalPath);
      await databaseFactory.deleteDatabase('${directory.path}/upgrade.db');
      await directory.delete();
    });
    final before = await AppDatabase.openDefault(fileName: 'upgrade.db');
    final oldRepository = TapTrackRepository(before);
    final demo = await oldRepository.saveLocalStudentProfile(
      srCode: '00-00000',
      fullName: 'Demo Student',
      program: 'CS',
    );
    await oldRepository.saveLocalStudentProfile(
      srCode: '24-10000',
      fullName: 'Roster Student',
      program: 'CS',
      nfcUid: '04:AA:BB:CC',
    );
    await before.raw.execute('DROP TABLE profile_photos');
    await before.raw.execute('DROP TABLE student_schedule_cache');
    await before.raw.execute('ALTER TABLE students DROP COLUMN name_parts');
    await before.raw.setVersion(2);
    await before.close();

    final after = await AppDatabase.openDefault(fileName: 'upgrade.db');
    try {
      final students = await TapTrackRepository(after)
          .listStudents(localAccountsOnly: true);
      expect(students.single.id, demo.id);
      expect(await after.raw.getVersion(), 6);
    } finally {
      await after.close();
    }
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

    test('creates the v2 schema and rejects duplicate enrollment', () async {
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
      final session = await repo.startSession(course.id, startedAt: start);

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
      final sessionB = await repo.startSession(
        secondCourseSession.id,
        startedAt: start,
      );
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

    test(
      'enrolls a registered section and finalizes absent students once',
      () async {
        final professor = await repo.saveProfessor(
          name: 'Teacher',
          department: 'CS',
          pinHash: 'test',
        );
        final course = await repo.createCourse(
          professorId: professor.id,
          code: 'CS101',
          section: 'A',
          title: 'CS',
        );
        final student = await repo.registerSchoolId(
          srCode: '24-10000',
          fullName: 'Student',
          program: 'CS',
          section: 'A',
          nfcUid: '04:11:22:33',
        );
        expect(student.section, 'A');
        await repo.enrollStudents(course.id, [student.id, student.id]);
        await repo.enrollStudents(course.id, [student.id]);
        expect(await repo.listStudentsByCourse(course.id), hasLength(1));
        final session = await repo.startSession(course.id);
        final closed = await repo.closeSession(session.id);
        final retried = await repo.closeSession(
          session.id,
          closedAt: closed.session.closedAt!.add(const Duration(minutes: 2)),
        );
        expect(closed.absentCount, 1);
        expect(retried.absentCount, 1);
        expect(retried.session.closedAt, closed.session.closedAt);
        await expectLater(
          repo.recordNfcTap(sessionId: session.id, rawUid: student.nfcUid!),
          throwsStateError,
        );
      },
    );

    test(
      'queues student registrations and preserves verified card bindings',
      () async {
        final student = await repo.createStudentAccount(
          srCode: '24-10000',
          fullName: 'Student',
          program: 'CS',
          section: 'A',
        );
        expect(await repo.listStudents(localAccountsOnly: true), hasLength(1));
        await repo.registerSchoolId(
          srCode: student.srCode,
          fullName: student.fullName,
          program: student.program,
          section: student.section,
          nfcUid: '04:11:22:33',
          localAccountId: student.id,
        );
        final queued = await db.raw.query('pending_registrations');
        expect(queued.single, containsPair('status', 'outbox'));
        expect(queued.single, containsPair('section', 'A'));
        await expectLater(
          repo.registerSchoolId(
            remoteRegistrationId: 'remote-pending',
            srCode: student.srCode,
            fullName: 'Other',
            program: 'IT',
            section: 'B',
            nfcUid: '04:22:33:44',
          ),
          throwsStateError,
        );
        final saved = await repo.findStudentById(student.id);
        expect(saved?.nfcUid, '04:11:22:33');
        expect(saved?.section, 'A');
      },
    );

    test(
      'installs a newer registration for the same card and ignores old replays',
      () async {
        Future<Student> receive(
          String id,
          String name, {
          bool edited = false,
        }) => repo.registerSchoolId(
          srCode: edited ? '24-10002' : '24-10000',
          fullName: name,
          program: 'CS',
          section: edited ? 'A, B' : 'A',
          nfcUid: '04:11:22:33',
          remoteRegistrationId: id,
        );
        final original = await receive('initial-registration', 'Student');
        final revised = await receive(
          'edited-registration',
          'Edited Student',
          edited: true,
        );
        final replay = await receive('initial-registration', 'Student');

        expect(revised.id, original.id);
        expect(revised.srCode, '24-10002');
        expect(revised.sections, ['A', 'B']);
        expect(revised.fullName, 'Edited Student');
        expect(replay.srCode, revised.srCode);
        expect(replay.fullName, revised.fullName);
        expect(await db.raw.query('pending_registrations'), hasLength(2));
      },
    );

    test(
      'imports student schedules once and keeps them private to the profile',
      () async {
        final first = await repo.createStudentAccount(
          srCode: '24-10000',
          fullName: 'Student',
          program: 'CS',
          section: 'A',
        );
        final second = await repo.createStudentAccount(
          srCode: '24-10001',
          fullName: 'Student Two',
          program: 'CS',
          section: 'A',
        );
        const draft = SchedielDraft(
          courseCode: 'CS101',
          section: 'A',
          courseTitle: 'CS',
          dayOfWeek: 1,
          startTime: '08:00',
          endTime: '09:00',
          room: 'R1',
        );
        expect(await repo.importStudentSchedules(first.id, [draft, draft]), 1);
        expect(
          (await repo.listStudentSchedules(first.id)).single.courseCode,
          'CS101',
        );
        expect(await repo.listStudentSchedules(second.id), isEmpty);

        final now = DateTime(2026);
        await repo.saveStudentScheduleCache(first.id, 'v1', [
          ScheduleItem(
            id: 'meeting',
            courseId: 'shared-course',
            courseCode: draft.courseCode,
            courseSection: draft.section,
            courseTitle: draft.courseTitle,
            dayOfWeek: draft.dayOfWeek,
            startTime: draft.startTime,
            endTime: draft.endTime,
            room: 'Updated room',
            createdAt: now,
            updatedAt: now,
          ),
        ]);
        expect(await repo.studentScheduleTag(first.id), 'v1');
        expect(await repo.studentScheduleTag(second.id), isNull);
        expect(
          (await repo.listStudentSchedules(first.id)).single.room,
          'Updated room',
        );
        expect(await repo.listStudentSchedules(second.id), isEmpty);
        await repo.saveStudentScheduleCache(first.id, 'v2', []);
        expect(await repo.studentScheduleTag(first.id), 'v2');
        expect((await repo.listStudentSchedules(first.id)).single.room, 'R1');
      },
    );
    test(
      'imports Schediel items and returns multi-row Today Overview',
      () async {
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
        final s1 = await repo.startSession(
          cs3103.id,
          startedAt: wednesdayMorning,
        );
        await repo.registerAndCheckInNfc(
          sessionId: s1.id,
          courseId: cs3103.id,
          nfcUid: '04:01:02:03',
          srCode: '24-20001',
          fullName: 'Student One',
          program: 'BSCS',
          at: wednesdayMorning,
        );

        final s2 = await repo.startSession(
          it2201.id,
          startedAt: wednesdayMorning,
        );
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
      },
    );

    group('publish audit fixes', () {
      late Professor prof;
      late Course course;

      setUp(() async {
        prof = await repo.saveProfessor(
          name: 'Prof. Elena Santos',
          department: 'CICS',
          pinHash: 'salt:hash',
        );
        course = await repo.createCourse(
          professorId: prof.id,
          code: 'CS 3103',
          section: 'Sec A',
          title: 'Operating Systems',
        );
      });

      test('normalizes SR codes', () {
        expect(TapTrackRepository.normalizeSrCode(' 2412345 '), '24-12345');
        expect(TapTrackRepository.normalizeSrCode('24-12345'), '24-12345');
        expect(TapTrackRepository.normalizeSrCode('abc'), 'ABC');
      });

      test('rejects a duplicate course code and section', () async {
        await expectLater(
          repo.createCourse(
            professorId: prof.id,
            code: 'cs 3103',
            section: 'sec a',
            title: 'Again',
          ),
          throwsStateError,
        );
      });

      test('manual check-in never overwrites a registered student', () async {
        final day = DateTime(2026, 12, 8, 8);
        final s1 = await repo.startSession(course.id, startedAt: day);
        await repo.registerAndCheckInNfc(
          sessionId: s1.id,
          courseId: course.id,
          nfcUid: '04:AA:BB:CC',
          srCode: '24-10001',
          fullName: 'Juan Dela Cruz',
          program: 'BS Information Technology',
          at: day,
        );
        await repo.closeSession(s1.id, closedAt: day);
        final s2 = await repo.startSession(course.id, startedAt: day);
        final res = await repo.recordManualCheckIn(
          sessionId: s2.id,
          courseId: course.id,
          srCode: '2410001',
          fullName: 'Typo Name',
          at: day,
        );
        expect(res.status, TapStatus.checkedIn);
        final saved = await repo.findStudentBySrCode('24-10001');
        expect(saved!.fullName, 'Juan Dela Cruz');
        expect(saved.program, 'BS Information Technology');
      });

      test('a session left open from yesterday is retired, not resumed', () async {
        final yesterday = DateTime(2026, 12, 7, 8);
        final stale = await repo.startSession(course.id, startedAt: yesterday);
        final today = DateTime(2026, 12, 8, 8);
        final fresh = await repo.resumeOrStartSession(course.id, now: today);
        expect(fresh.id, isNot(stale.id));
        expect(await repo.getSession(stale.id), isNull);
        final again = await repo.resumeOrStartSession(course.id, now: today);
        expect(again.id, fresh.id);
      });

      test('grace period starts at the scheduled time when opened early', () async {
        await repo.addSchedule(
          courseId: course.id,
          dayOfWeek: DateTime(2026, 12, 8).weekday,
          startTime: '08:30',
          endTime: '10:00',
          room: 'Lab',
        );
        final opened = DateTime(2026, 12, 8, 8, 10);
        final session = await repo.startSession(course.id, startedAt: opened);
        expect(session.lateCutoffMinutes, 35);
      });

      test('rejects backwards and overlapping class slots', () async {
        Future<void> add(String start, String end) => repo.addSchedule(
          courseId: course.id,
          dayOfWeek: 1,
          startTime: start,
          endTime: end,
          room: 'Lab',
        );
        await expectLater(add('10:00', '09:00'), throwsStateError);
        await add('08:00', '09:30');
        await expectLater(add('09:00', '10:00'), throwsStateError);
        await add('09:30', '11:00');
      });

      test('deleting a folder hides its schedule and sessions', () async {
        await repo.addSchedule(
          courseId: course.id,
          dayOfWeek: 1,
          startTime: '08:00',
          endTime: '09:00',
          room: 'Lab',
        );
        await repo.startSession(course.id);
        await repo.deleteCourse(course.id);
        expect(await repo.listCoursesByProfessor(prof.id), isEmpty);
        expect(await repo.listAllSchedules(prof.id), isEmpty);
        expect(await repo.getOpenSessionForCourse(course.id), isNull);
      });

      test('deleting a professor account removes it from this phone', () async {
        await repo.deleteAccount(AppRole.professor, prof.id);
        expect(await repo.findProfessorById(prof.id), isNull);
        expect(await repo.listCoursesByProfessor(prof.id), isEmpty);
      });
    });
  });
}
