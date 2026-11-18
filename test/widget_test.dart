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
