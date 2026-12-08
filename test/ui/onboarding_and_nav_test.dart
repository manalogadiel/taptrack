import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/db/app_database.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/ui/screens/create_account_screen.dart';
import 'package:taptrack/ui/screens/select_account_screen.dart';
import 'package:taptrack/ui/screens/student_digital_id_screen.dart';
import 'package:taptrack/ui/widgets/floating_bottom_nav.dart';
import 'package:taptrack/ui/widgets/pin_prompt_dialog.dart';
import 'package:taptrack/ui/widgets/profile_avatar.dart';
import 'package:taptrack/ui/widgets/taptrack_logo.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  group('Onboarding, PIN Lock, Student ID & Floating Bottom Nav', () {
    late AppDatabase db;
    late TapTrackRepository repo;
    late PinLockService pinLock;

    setUp(() async {
      db = await AppDatabase.openInMemory();
      repo = TapTrackRepository(db);
      pinLock = PinLockService(store: InMemoryKeyValueStore());
    });

    tearDown(() async {
      await db.close();
    });

    testWidgets(
      'CreateAccountScreen switches staged role cards and completes Professor setup',
      (tester) async {
        AppRole? completedRole;
        String? completedId;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: CreateAccountScreen(
              repository: repo,
              pinLockService: pinLock,
              onCompleted: (role, id) {
                completedRole = role;
                completedId = id;
              },
            ),
          ),
        );

        expect(find.text('Professor Mode'), findsOneWidget);
        expect(find.text('Student Mode'), findsOneWidget);

        // Switch staged card to Student, then back to Professor
        await tester.tap(find.byKey(const Key('stage_tab_student')));
        await tester.pumpAndSettle();
        expect(find.text('Digital ID · Schedule'), findsOneWidget);

        await tester.tap(find.byKey(const Key('stage_tab_professor')));
        await tester.pumpAndSettle();
        expect(find.text('Scan IDs · Export PDFs'), findsOneWidget);

        final continueBtn = find.byKey(const Key('role_continue_btn'));
        await tester.ensureVisible(continueBtn);
        await tester.pumpAndSettle();
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('prof_name_field')),
          'Prof. Elena Santos',
        );
        await tester.enterText(
          find.byKey(const Key('prof_dept_field')),
          'CICS',
        );
        await tester.enterText(
          find.byKey(const Key('prof_pin_field')),
          '1234',
        );

        final submitFinder = find.byKey(const Key('complete_onboarding_btn'));
        await tester.ensureVisible(submitFinder);
        await tester.pumpAndSettle();
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(completedRole, AppRole.professor);
        expect(completedId, isNotNull);
        final savedProf = await repo.getActiveProfessor();
        expect(savedProf?.name, 'Prof. Elena Santos');
        expect(PinHasher.verifyPin('1234', savedProf!.pinHash), isTrue);
      },
    );

    testWidgets(
      'SelectAccountScreen shows saved profiles with first-letter circle and Add Account tile',
      (tester) async {
        await repo.saveProfessor(
          name: 'Prof. Elena Santos',
          department: 'CICS',
          pinHash: PinHasher.hashPin('1234'),
        );
        await repo.createStudentAccount(
          srCode: '24-10001',
          fullName: 'Juan A. Dela Cruz',
          program: 'BS Computer Science',
          section: 'CS-3101',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: SelectAccountScreen(
              repository: repo,
              pinLockService: pinLock,
              onCompleted: (_, _) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Select Account'), findsOneWidget);
        expect(find.text('Prof. Elena Santos'), findsOneWidget);
        expect(find.text('Juan A. Dela Cruz'), findsOneWidget);
        expect(find.byType(ProfileAvatar), findsNWidgets(2));
        expect(ProfileAvatar.firstLetterFor('Prof. Elena Santos'), 'E');
        expect(ProfileAvatar.firstLetterFor('Juan A. Dela Cruz'), 'J');

        // Tapping Add Account navigates to separate CreateAccountScreen
        await tester.tap(find.byKey(const Key('add_account_tile')));
        await tester.pumpAndSettle();
        expect(find.text('Select Mode'), findsOneWidget);
      },
    );

    testWidgets('PinPromptDialog rejects wrong PIN and accepts valid PIN', (
      tester,
    ) async {
      await pinLock.setPin('4321');
      bool? verifiedResult;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () async {
                    verifiedResult = await PinPromptDialog.verifyWithDialog(
                      context,
                      pinLock,
                    );
                  },
                  child: const Text('Unlock'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Unlock'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('pin_prompt_input')), '0000');
      await tester.tap(find.byKey(const Key('pin_prompt_submit')));
      await tester.pumpAndSettle();

      expect(find.text('Incorrect 4-digit PIN'), findsOneWidget);
      expect(verifiedResult, isNull);

      await tester.enterText(find.byKey(const Key('pin_prompt_input')), '4321');
      await tester.tap(find.byKey(const Key('pin_prompt_submit')));
      await tester.pumpAndSettle();

      expect(verifiedResult, isTrue);
    });

    testWidgets('Student Digital ID pauses QR rotation when backgrounded', (
      tester,
    ) async {
      var switched = false;
      var now = DateTime(2026, 11, 18, 9, 0);
      final student = Student(
        id: 'stu-1',
        srCode: '24-10001',
        fullName: 'Juan A. Dela Cruz',
        program: 'BS Computer Science',
        nfcUid: '04:AA:BB:CC',
        createdAt: now,
        updatedAt: now,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: StudentDigitalIdScreen(
            student: student,
            clock: () => now,
            onSettings: () => switched = true,
          ),
        ),
      );

      expect(find.text('Juan A. Dela Cruz'), findsOneWidget);
      expect(find.text('24-10001 • BS Computer Science'), findsOneWidget);
      await tester.tap(find.byKey(const Key('student_settings_btn')));
      expect(switched, isTrue);

      expect(find.text('QR refreshes in 30s'), findsOneWidget);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      now = now.add(const Duration(seconds: 31));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('QR refreshes in 30s'), findsOneWidget);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(find.text('QR refreshes in 29s'), findsOneWidget);
    });

    testWidgets(
      'FloatingBottomNav shows three icons and the original NFC glyph on the right',
      (tester) async {
        NavTab? tappedTab;
        var scanTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            home: Scaffold(
              body: Align(
                alignment: Alignment.bottomCenter,
                child: FloatingBottomNav(
                  activeTab: NavTab.home,
                  onSelectTab: (tab) => tappedTab = tab,
                  onScanTap: () => scanTapped = true,
                ),
              ),
            ),
          ),
        );

        expect(find.byTooltip('Home'), findsOneWidget);
        expect(find.byTooltip('Schedule'), findsOneWidget);
        expect(find.byTooltip('PDFs'), findsNothing);
        expect(find.byTooltip('Settings'), findsOneWidget);

        final home = tester.getCenter(find.byTooltip('Home'));
        final schedule = tester.getCenter(find.byTooltip('Schedule'));
        final settings = tester.getCenter(find.byTooltip('Settings'));
        expect(schedule.dx - home.dx, inInclusiveRange(48, 56));
        expect(settings.dx - schedule.dx, inInclusiveRange(48, 56));

        await tester.tap(find.byTooltip('Schedule'));
        expect(tappedTab, NavTab.schedule);

        await tester.tap(find.byKey(const Key('nav_scan_btn')));
        expect(scanTapped, isTrue);
        final scan = find.byKey(const Key('nav_scan_btn'));
        expect(
          find.descendant(
            of: scan,
            matching: find.byType(TapTrackLogo),
          ),
          findsOneWidget,
        );
        expect(
          tester.getCenter(scan).dx,
          greaterThan(tester.getCenter(find.byTooltip('Settings')).dx),
        );
      },
    );
  });
}
