import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:taptrack/data/db/app_database.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/main.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/widgets/nfc_tap_guide.dart';
import 'package:taptrack/ui/widgets/pvc_id_card_3d.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  testWidgets('TapTrackApp boots to role onboarding on fresh launch', (
    tester,
  ) async {
    final db = await AppDatabase.openInMemory();
    addTearDown(db.close);

    await tester.pumpWidget(
      TapTrackApp(
        repository: TapTrackRepository(db),
        pinLockService: PinLockService(store: InMemoryKeyValueStore()),
        nfcService: MockNfcService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TapTrack'), findsOneWidget);
    expect(find.text('Professor Mode'), findsOneWidget);
    expect(find.text('Student Mode'), findsOneWidget);
  });

  testWidgets('students can view their cached class schedule offline', (
    tester,
  ) async {
    final db = await AppDatabase.openInMemory();
    addTearDown(db.close);
    final repo = TapTrackRepository(db);
    final pin = PinLockService(store: InMemoryKeyValueStore());
    final student = await repo.createStudentAccount(
      srCode: '24-10000',
      fullName: 'Student Reyes',
      program: 'CS',
      section: 'A',
    );
    final now = DateTime(2026);
    await repo.saveStudentScheduleCache(student.id, 'v1', [
      ScheduleItem(
        id: 'meeting',
        courseId: 'course',
        courseCode: 'CS 3103',
        courseSection: 'A',
        courseTitle: 'Operating Systems',
        dayOfWeek: DateTime.monday,
        startTime: '08:00',
        endTime: '09:30',
        room: 'Lab 304',
        createdAt: now,
        updatedAt: now,
      ),
    ]);
    await pin.activateProfile(AppRole.student, student.id);
    await tester.pumpWidget(
      TapTrackApp(
        repository: repo,
        pinLockService: pin,
        nfcService: MockNfcService(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Schedule'));
    await tester.pumpAndSettle();
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('CS 3103 • A'), findsOneWidget);
    expect(find.textContaining('Lab 304'), findsOneWidget);
    expect(find.textContaining('QR refreshes'), findsNothing);
    await tester.tap(find.byTooltip('Digital ID'));
    await tester.pumpAndSettle();
    expect(find.textContaining('QR refreshes'), findsOneWidget);
  });

  for (final throughRegistration in [false, true]) {
    testWidgets(
      throughRegistration
          ? 'duplicate registration opens the existing student account after confirmation'
          : 'school ID sign-in requires the matching SR code',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        final db = await AppDatabase.openInMemory();
        addTearDown(db.close);
        final repo = TapTrackRepository(db);
        final pin = PinLockService(store: InMemoryKeyValueStore());
        final reader = MockNfcService();
        final saved = await repo.registerSchoolId(
          srCode: '24-10055',
          fullName: 'Saved Student',
          program: 'CS',
          section: 'CS 3103',
          nfcUid: '04:AB:12:CD',
          remoteRegistrationId: 'registration-1',
        );
        final draft = await repo.createStudentAccount(
          srCode: '24-10000',
          fullName: 'Draft Student',
          program: 'CS',
          section: 'CS 3103',
        );
        await pin.activateProfile(AppRole.student, draft.id);
        await tester.pumpWidget(
          TapTrackApp(
            repository: repo,
            pinLockService: pin,
            nfcService: reader,
          ),
        );
        await tester.pumpAndSettle();
        final action = find.text(
          throughRegistration ? 'Register School ID' : 'Sign in with school ID',
        );
        await tester.scrollUntilVisible(action, 140);
        await tester.tap(action);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        reader.emitTap('04:AB:12:CD');
        await tester.pumpAndSettle();

        if (throughRegistration) {
          for (final entry in {
            'sr': saved.srCode,
            'first': 'Draft',
            'last': 'Student',
            'section': 'IT 1105',
          }.entries) {
            final field = find.byKey(Key('quick_reg_${entry.key}_field'));
            await tester.ensureVisible(field);
            await tester.enterText(field, entry.value);
          }
          FocusManager.instance.primaryFocus?.unfocus();
          final submit = find.byKey(const Key('quick_reg_submit_btn'));
          await tester.ensureVisible(submit);
          await tester.pumpAndSettle();
          await tester.tap(submit);
          await tester.pumpAndSettle();
          expect(find.text('Open your saved profile?'), findsOneWidget);
        } else {
          final field = find.byKey(const Key('school_id_sign_in_sr'));
          await tester.enterText(field, draft.srCode);
          await tester.tap(find.text('Sign in'));
          await tester.pumpAndSettle();
          expect(
            find.text(
              'No profile on this phone matches this card and SR code.',
            ),
            findsOneWidget,
          );
          expect(await pin.getActiveProfileId(), draft.id);
          await tester.enterText(field, saved.srCode);
        }

        await tester.tap(find.text('Sign in'));
        await tester.pumpAndSettle();
        expect(find.text('Saved Student'), findsOneWidget);
        expect(find.text('Register School ID'), findsNothing);
        expect(await pin.getActiveProfileId(), saved.id);
        expect((await repo.findStudentById(saved.id))?.section, 'CS 3103');
        expect((await repo.findStudentById(draft.id))?.nfcUid, isNull);
        expect(await repo.listStudents(), hasLength(2));
      },
    );
  }

  for (final role in [AppRole.professor, AppRole.student]) {
    testWidgets('${role.name} can register an ID from the scan page', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      final db = await AppDatabase.openInMemory();
      addTearDown(db.close);
      final repo = TapTrackRepository(db);
      final pin = PinLockService(store: InMemoryKeyValueStore());
      final reader = MockNfcService();
      final professor = await repo.saveProfessor(
        name: 'Professor Santos',
        department: 'CS',
        pinHash: PinHasher.hashPin('1234'),
      );
      final student = await repo.createStudentAccount(
        srCode: '24-10000',
        fullName: 'Student Reyes',
        program: 'CS',
        section: 'A',
      );
      await pin.activateProfile(
        role,
        role == AppRole.professor ? professor.id : student.id,
      );
      await tester.pumpWidget(
        TapTrackApp(repository: repo, pinLockService: pin, nfcService: reader),
      );
      await tester.pumpAndSettle();
      if (role == AppRole.professor) {
        await tester.tap(find.byTooltip('Settings'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Register ID'));
      } else {
        final register = find.text('Register School ID');
        await tester.scrollUntilVisible(register, 120);
        await tester.pump();
        await tester.tap(register);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(PvcIdCard3D), findsOneWidget);
      expect(find.byType(NfcTapGuide), findsOneWidget);
      reader.emitTap('04:AB:12:CD');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Student details'), findsOneWidget);
      expect(find.byType(NfcTapGuide), findsNothing);
      for (final field in {
        'sr': '24-10000',
        'first': 'Student',
        'last': 'Reyes',
        if (role == AppRole.professor) 'prog': 'CS',
        'section': 'A',
      }.entries) {
        final input = find.byKey(Key('quick_reg_${field.key}_field'));
        final textField = tester.widget<TextField>(input);
        expect(textField.controller!.text, isEmpty);
        expect(textField.readOnly, isFalse);
        expect(textField.decoration?.labelText, isNull);
        expect(textField.decoration?.hintText, isNotEmpty);
        await tester.ensureVisible(input);
        await tester.pump();
        await tester.enterText(input, field.value);
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      final submit = find.byKey(const Key('quick_reg_submit_btn'));
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit.hitTestable());
      await tester.pumpAndSettle();
      expect((await repo.findStudentById(student.id))?.nfcUid, '04:AB:12:CD');
      expect(find.text('Card registered'), findsOneWidget);
      if (role == AppRole.student) {
        await tester.tap(find.byTooltip('Edit profile'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        reader.emitTap('04:22:33:44');
        await tester.pump();
        expect(find.text('Student details'), findsNothing);
        reader.emitTap('04:AB:12:CD');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        for (final entry in {
          'sr': '24-10055',
          'middle': 'Q',
          'last': 'Reyes Updated',
          'section': 'A, B',
        }.entries) {
          final field = find.byKey(Key('quick_reg_${entry.key}_field'));
          await tester.ensureVisible(field);
          await tester.pump();
          await tester.enterText(field, entry.value);
        }
        FocusManager.instance.primaryFocus?.unfocus();
        await tester.pumpAndSettle();
        final save = find.text('Save Changes');
        await tester.ensureVisible(save);
        await tester.pumpAndSettle();
        await tester.tap(save.hitTestable());
        await tester.pumpAndSettle();
        expect(find.text('Student Q. Reyes Updated'), findsOneWidget);
        final edited = (await repo.findStudentById(student.id))!;
        expect(edited.nfcUid, '04:AB:12:CD');
        expect(edited.srCode, '24-10055');
        expect(edited.sections, ['A', 'B']);
        expect(edited.nameParts?.middleInitial, 'Q.');
        expect(await db.raw.query('pending_registrations'), hasLength(2));
      }
    });
  }

  testWidgets(
    'logout preserves accounts and the professor unlocks with their own PIN',
    (tester) async {
      final db = await AppDatabase.openInMemory();
      addTearDown(db.close);
      final repo = TapTrackRepository(db);
      final pin = PinLockService(store: InMemoryKeyValueStore());
      final professor = await repo.saveProfessor(
        name: 'Professor Santos',
        department: 'CS',
        pinHash: PinHasher.hashPin('1234'),
      );
      final student = await repo.createStudentAccount(
        srCode: '24-10000',
        fullName: 'Student Reyes',
        program: 'CS',
        section: 'A',
      );
      await pin.activateProfile(AppRole.professor, professor.id);
      await tester.pumpWidget(
        TapTrackApp(
          repository: repo,
          pinLockService: pin,
          nfcService: MockNfcService(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Digital ID'), findsNothing);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log Out'));
      await tester.pumpAndSettle();
      expect(await pin.getActiveRole(), isNull);
      expect(find.text('Professor Santos'), findsOneWidget);
      expect(find.text('Student Reyes'), findsOneWidget);
      await tester.tap(find.text('Professor Santos'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('pin_prompt_input')), '9999');
      await tester.tap(find.byKey(const Key('pin_prompt_submit')));
      await tester.pumpAndSettle();
      expect(find.text('Incorrect 4-digit PIN'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('pin_prompt_input')), '1234');
      await tester.tap(find.byKey(const Key('pin_prompt_submit')));
      await tester.pumpAndSettle();
      expect(await pin.getActiveProfileId(), professor.id);
      await tester.tap(find.byTooltip('Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log Out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Student Reyes'));
      await tester.pumpAndSettle();
      expect(await pin.getActiveProfileId(), student.id);
      expect(find.text('Digital ID'), findsOneWidget);
      await tester.tap(find.byKey(const Key('student_settings_btn')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Log Out'));
      await tester.tap(find.text('Log Out'));
      await tester.pumpAndSettle();
      expect(await pin.getActiveRole(), isNull);
      expect(find.text('Student Reyes'), findsOneWidget);
      expect(find.byKey(const Key('nav_scan_btn')), findsNothing);
    },
  );
}
