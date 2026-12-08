import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/db/app_database.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/sync/cloud_registration_sync_service.dart';
import 'package:taptrack/ui/screens/course_folder_screen.dart';
import 'package:taptrack/ui/screens/home_screen.dart';
import 'package:taptrack/ui/screens/pdf_viewer_screen.dart';
import 'package:taptrack/ui/screens/schedule_screen.dart';
import 'package:taptrack/ui/widgets/schedule_week_grid.dart';
import 'package:taptrack/ui/screens/settings_screen.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  group('Home, Schedule, Course Folder, PDFs & Settings screens', () {
    late AppDatabase db;
    late TapTrackRepository repo;
    late PinLockService pinLock;
    late Professor prof;

    setUp(() async {
      db = await AppDatabase.openInMemory();
      repo = TapTrackRepository(db);
      pinLock = PinLockService(store: InMemoryKeyValueStore());
      await pinLock.setPin('1234');
      prof = await repo.saveProfessor(
        name: 'Prof. Elena Santos',
        department: 'CICS',
        pinHash: 'salt:hash',
      );
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets(
      'HomeScreen renders Course Folders and multi-row Today Overview',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final today = DateTime(2026, 11, 18, 9, 0); // Wednesday
        final c1 = await repo.createCourse(
          professorId: prof.id,
          code: 'CS 3103',
          section: 'Sec A',
          title: 'Operating Systems',
          colorToken: FolderColorToken.cobalt,
        );
        final c2 = await repo.createCourse(
          professorId: prof.id,
          code: 'IT 2201',
          section: 'Sec B',
          title: 'Networking',
          colorToken: FolderColorToken.coral,
        );

        await repo.addSchedule(
          courseId: c1.id,
          dayOfWeek: today.weekday,
          startTime: '08:30',
          endTime: '10:00',
          room: 'Lab 304',
        );
        await repo.addSchedule(
          courseId: c2.id,
          dayOfWeek: today.weekday,
          startTime: '13:30',
          endTime: '15:00',
          room: 'Rm 202',
        );

        final s1 = await repo.startSession(c1.id, startedAt: today);
        await repo.registerAndCheckInNfc(
          sessionId: s1.id,
          courseId: c1.id,
          nfcUid: '04:01:02:03',
          srCode: '24-10001',
          fullName: 'Juan A. Dela Cruz',
          program: 'BSCS',
          at: today,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: HomeScreen(
                repository: repo,
                professor: prof,
                onCoursesChanged: () {},
                onStartAttendance: (_) async {},
                todayClock: () => today,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Course Folders'), findsNWidgets(2));
        expect(find.text('CS 3103 • Sec A'), findsOneWidget);
        expect(find.text('CS 3103  Sec A'), findsOneWidget);
        expect(find.text('IT 2201 • Sec B'), findsOneWidget);
        expect(find.text('IT 2201  Sec B'), findsOneWidget);
        expect(find.text('Add New'), findsOneWidget);
        expect(find.text("Today's Overview"), findsOneWidget);
        // Active 8:30 AM class is focused with NOW, Start Scan & live counts.
        expect(find.text('NOW'), findsOneWidget);
        expect(find.text('Start Scan'), findsOneWidget);
        expect(find.text('Present'), findsOneWidget);
        expect(find.text('8:30 AM'), findsOneWidget);
        expect(find.text('1:30 PM'), findsOneWidget);
        expect(find.text('Offline Ready'), findsNothing);

        // Tapping the upcoming compact card expands it with UP NEXT & Start Scan.
        await tester.tap(find.text('IT 2201  Sec B'));
        await tester.pumpAndSettle();
        expect(find.text('UP NEXT'), findsOneWidget);
        expect(find.text('Start Scan'), findsOneWidget);
      },
    );

    testWidgets(
      'HomeScreen does not highlight NOW after the last class has ended',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final evening = DateTime(2026, 11, 18, 19, 30); // 7:30 PM
        final c1 = await repo.createCourse(
          professorId: prof.id,
          code: 'CS 3103',
          section: 'Sec A',
          title: 'Operating Systems',
        );
        final c2 = await repo.createCourse(
          professorId: prof.id,
          code: 'IT 2201',
          section: 'Sec B',
          title: 'Networking',
        );
        await repo.addSchedule(
          courseId: c1.id,
          dayOfWeek: evening.weekday,
          startTime: '08:30',
          endTime: '10:00',
          room: 'Lab 304',
        );
        await repo.addSchedule(
          courseId: c2.id,
          dayOfWeek: evening.weekday,
          startTime: '17:00',
          endTime: '19:00',
          room: 'Rm 202',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: HomeScreen(
                repository: repo,
                professor: prof,
                onCoursesChanged: () {},
                onStartAttendance: (_) async {},
                todayClock: () => evening,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('NOW'), findsNothing);
        expect(find.text('UP NEXT'), findsNothing);
        expect(find.text('Start Scan'), findsNothing);
        expect(find.text('CS 3103  Sec A'), findsOneWidget);
        expect(find.text('IT 2201  Sec B'), findsOneWidget);

        // Tapping a finished class reveals ENDED + Present/Late/Absent details.
        await tester.tap(find.text('IT 2201  Sec B'));
        await tester.pumpAndSettle();
        expect(find.text('ENDED'), findsOneWidget);
        expect(find.text('NOW'), findsNothing);
        expect(find.text('Present'), findsOneWidget);
        expect(find.text('Start Scan'), findsNothing);
      },
    );

    testWidgets(
      'Professor filters by section and confirms multiple-section enrollment',
      (tester) async {
        final course = await repo.createCourse(
          professorId: prof.id,
          code: 'CS 3103',
          section: 'Sec A',
          title: 'Operating Systems',
        );
        final student = await repo.registerSchoolId(
          srCode: '24-10001',
          fullName: 'Juan Dela Cruz',
          program: 'CS',
          section: 'CS 3103, IT 1105',
          nfcUid: '04:01:02:03',
        );
        await repo.registerSchoolId(
          srCode: '24-10002',
          fullName: 'Maria Santos',
          program: 'CS',
          section: 'CS 3201',
          nfcUid: '04:02:02:03',
        );
        var rosterChanges = 0;
        await tester.pumpWidget(
          MaterialApp(
            home: CourseFolderScreen(
              repository: repo,
              professor: prof,
              course: course,
              onStartAttendance: (_) async {},
              onRosterChanged: () => rosterChanges++,
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Students'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add students'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All sections'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('IT 1105').last);
        await tester.pumpAndSettle();
        expect(find.text('Maria Santos'), findsNothing);
        expect(
          find.text('Multiple sections. Verify class membership.'),
          findsOneWidget,
        );
        await tester.enterText(find.byType(TextField), '24-10001');
        await tester.tap(find.text('Juan Dela Cruz'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add selected (1)'));
        await tester.pumpAndSettle();
        expect(find.text('Verify class membership'), findsOneWidget);
        await tester.tap(find.text('Confirm and add'));
        await tester.pumpAndSettle();

        expect(find.text('Juan Dela Cruz'), findsOneWidget);
        expect(
          (await repo.listStudentsByCourse(course.id)).single.id,
          student.id,
        );
        expect(rosterChanges, 1);
      },
    );

    testWidgets(
      'ScheduleScreen imports Schediel JSON and launches attendance',
      (tester) async {
        final wednesday = DateTime(2026, 11, 18, 8, 0);
        Course? launchedCourse;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: ScheduleScreen(
                repository: repo,
                professor: prof,
                clock: () => wednesday,
                onStartAttendance: (course) async {
                  launchedCourse = course;
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('schediel_import_btn')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('schediel_import_input')),
          '[{"courseCode":"CS 3103","section":"Sec A","title":"Operating Systems","day":"Wed","startTime":"08:30","endTime":"10:00","room":"Lab 304"}]',
        );
        await tester.tap(find.byKey(const Key('schediel_import_submit')));
        await tester.pumpAndSettle();

        expect(find.text('CS 3103 • Sec A'), findsWidgets);

        final startBtn = find.byKey(const Key('schedule_start_attendance_btn'));
        await tester.ensureVisible(startBtn);
        await tester.tap(startBtn);
        await tester.pumpAndSettle();

        expect(launchedCourse?.code, 'CS 3103');
        await tester.tap(find.text('Week'));
        await tester.pumpAndSettle();
        expect(find.byType(ScheduleWeekGrid), findsOneWidget);
        expect(find.text('Mon'), findsOneWidget);
        expect(find.text('Sun'), findsOneWidget);
        await tester.tap(find.text('Today'));
        await tester.pumpAndSettle();
        expect(find.byType(ScheduleWeekGrid), findsNothing);
      },
    );

    testWidgets(
      'course folder keeps PDFs and Settings keeps registration sync',
      (tester) async {
        final c1 = await repo.createCourse(
          professorId: prof.id,
          code: 'CS 3103',
          section: 'Sec A',
          title: 'Operating Systems',
        );
        final s1 = await repo.startSession(c1.id);
        await repo.registerAndCheckInNfc(
          sessionId: s1.id,
          courseId: c1.id,
          nfcUid: '04:01:02:03',
          srCode: '24-10001',
          fullName: 'Juan A. Dela Cruz',
          program: 'BSCS',
        );
        await repo.closeSession(s1.id);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: CourseFolderScreen(
              repository: repo,
              professor: prof,
              course: c1,
              onStartAttendance: (_) async {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('CS 3103 • Sec A'), findsOneWidget);
        expect(find.byTooltip('Preview PDF'), findsOneWidget);
        expect(find.byTooltip('Share PDF'), findsOneWidget);
        await tester.tap(find.byTooltip('Preview PDF'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.byType(PdfViewerScreen), findsOneWidget);
        expect(find.text('PDF Preview'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Students'));
        await tester.pumpAndSettle();
        expect(find.text('Juan A. Dela Cruz'), findsOneWidget);

        ThemeMode? changedTheme;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: SettingsScreen(
                repository: repo,
                pinLockService: pinLock,
                professor: prof,
                themeMode: ThemeMode.dark,
                onThemeModeChanged: (mode) => changedTheme = mode,
                onLogout: () {},
                cloud: CloudRegistrationSyncService(
                  repo,
                  storage: InMemoryKeyValueStore(),
                  hostedEndpoint: '',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Prof. Elena Santos'), findsOneWidget);
        await tester.tap(find.text('Light'));
        expect(changedTheme, ThemeMode.light);
        final sync = find.text('Registration Sync');
        await tester.ensureVisible(sync);
        await tester.tap(sync);
        await tester.pumpAndSettle();
        expect(find.text('HTTPS endpoint'), findsOneWidget);
      },
    );

    testWidgets('hosted registration needs only a profile access token', (
      tester,
    ) async {
      final prof = await repo.saveProfessor(
        name: 'Prof. Elena Santos',
        department: 'CS',
        pinHash: '1234',
      );
      final storage = InMemoryKeyValueStore();
      final old = CloudRegistrationSyncService(
        repo,
        storage: storage,
        hostedEndpoint: '',
      );
      const token = '12345678901234567890123456789012';
      final stale = CloudRegistrationConnection(
        'https://old.example/registrations',
        token,
      );
      await old.configure(prof.id, stale);
      const endpoint = 'https://taptrack.example/registrations';
      final hosted = CloudRegistrationSyncService(
        repo,
        storage: storage,
        hostedEndpoint: endpoint,
        deviceRegistration: false,
      );

      expect(await hosted.connection(prof.id), isNull);
      expect(() => hosted.configure(prof.id, stale), throwsFormatException);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsScreen(
              repository: repo,
              pinLockService: pinLock,
              professor: prof,
              themeMode: ThemeMode.dark,
              onThemeModeChanged: (_) {},
              onLogout: () {},
              cloud: hosted,
            ),
          ),
        ),
      );
      final sync = find.text('Registration Sync');
      await tester.ensureVisible(sync);
      await tester.tap(sync);
      await tester.pumpAndSettle();

      expect(find.text('HTTPS endpoint'), findsNothing);
      await tester.enterText(find.byType(TextField), token);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final saved = await hosted.connection(prof.id);
      expect(saved?.endpoint.toString(), endpoint);
      expect(saved?.token, token);
    });

    testWidgets('hosted sync requests approval only for professor devices', (
      tester,
    ) async {
      final professor = await repo.saveProfessor(
        name: 'Prof. Elena Santos',
        department: 'CS',
        pinHash: '1234',
      );
      final student = await repo.createStudentAccount(
        srCode: '24-10000',
        fullName: 'Student Reyes',
        program: 'CS',
        section: 'A',
      );
      var opened = 0;
      for (final role in AppRole.values) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SettingsScreen(
                repository: repo,
                pinLockService: pinLock,
                professor: role == AppRole.professor ? professor : null,
                student: role == AppRole.student ? student : null,
                themeMode: ThemeMode.system,
                onThemeModeChanged: (_) {},
                onLogout: () {},
                cloud: CloudRegistrationSyncService(
                  repo,
                  storage: InMemoryKeyValueStore(),
                  hostedEndpoint: 'https://taptrack.example/registrations',
                  deviceRegistration: true,
                ),
                syncResult: RegistrationSyncResult.unconfigured,
                onRequestProfessorAccess: () => opened++,
              ),
            ),
          ),
        );
        final signIn = find.text(
          role == AppRole.professor
              ? 'Request professor access'
              : 'Registration Sync',
        );
        await tester.ensureVisible(signIn);
        await tester.pump();
        await tester.tap(signIn);
        await tester.pumpAndSettle();
        expect(find.text('Access token'), findsNothing);
      }
      expect(opened, 1);
    });
  });
}
