import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/db/app_database.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/services/qr/qr_token_codec.dart';
import 'package:taptrack/ui/screens/scanner_screen.dart';
import 'package:taptrack/ui/widgets/pvc_id_card_3d.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  group('PvcIdCard3D & ScannerScreen', () {
    late AppDatabase db;
    late TapTrackRepository repo;
    late MockNfcService mockNfc;
    late Professor prof;
    late Course course;

    setUp(() async {
      db = await AppDatabase.openInMemory();
      repo = TapTrackRepository(db);
      mockNfc = MockNfcService();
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

    tearDown(() async {
      await db.close();
    });

    testWidgets('PvcIdCard3D displays official BatStateU placeholder face', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          home: const Scaffold(
            body: Center(
              child: PvcIdCard3D(glowState: ScannerGlowState.waiting),
            ),
          ),
        ),
      );

      expect(find.text('BATANGAS STATE UNIVERSITY'), findsOneWidget);
      expect(find.text('The National Engineering University'), findsOneWidget);
      expect(find.text('JUAN A.\nDELA CRUZ'), findsOneWidget);
      expect(find.text('BS Computer Science'), findsOneWidget);
      expect(find.text('00-00000'), findsOneWidget);
      expect(find.text('www.batstate-u.edu.ph'), findsOneWidget);
    });

    testWidgets('classic scanner shows QR fallback when NFC is off', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: ScannerScreen(
            repository: repo,
            professor: prof,
            course: course,
            nfcService: MockNfcService(state: NfcHardwareState.disabled),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('NFC is off'), findsOneWidget);
      expect(find.text('QR'), findsOneWidget);
      expect(find.text('Waiting for ID tap...'), findsNothing);
      await tester.tap(find.text('QR'));
      await tester.pump();
      expect(find.byKey(const ValueKey('qr-stage')), findsOneWidget);
      expect(find.byType(MobileScanner), findsOneWidget);
      expect(find.text('Open QR camera'), findsNothing);
      final viewfinder = tester.getSize(
        find.byKey(const ValueKey('qr-viewfinder')),
      );
      expect(viewfinder.width, viewfinder.height);

      expect(find.byType(PvcIdCard3D), findsNothing);
      await tester.tap(find.text('NFC'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(PvcIdCard3D), findsOneWidget);
      expect(find.byKey(const ValueKey('qr-stage')), findsNothing);
    });

    testWidgets(
      'NFC works in QR mode, after resume, and after switching back',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2200);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        // Seed one pre-enrolled student ("Maria Clara") in this course via a closed earlier session
        final preStart = DateTime.now().subtract(const Duration(days: 1));
        final preSession = await repo.startSession(
          course.id,
          startedAt: preStart,
        );
        await repo.registerAndCheckInNfc(
          sessionId: preSession.id,
          courseId: course.id,
          nfcUid: '04:AA:BB:CC',
          srCode: '24-10002',
          fullName: 'Maria Clara',
          program: 'BS Computer Science',
          at: preStart,
        );
        await repo.closeSession(preSession.id, closedAt: preStart);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: ScannerScreen(
              repository: repo,
              professor: prof,
              course: course,
              nfcService: mockNfc,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('scanner_back_btn')), findsOneWidget);
        expect(find.text('CS 3103 • Sec A'), findsOneWidget);
        expect(find.text('0 / 1'), findsOneWidget);
        expect(find.byKey(const Key('scanner_status_dot')), findsOneWidget);
        expect(find.text('Waiting for ID tap...'), findsOneWidget);
        expect(find.text('QR'), findsOneWidget);
        expect(find.byKey(const Key('scanner_manual_btn')), findsOneWidget);
        expect(
          find.byKey(const Key('scanner_end_session_btn')),
          findsOneWidget,
        );

        await tester.tap(find.text('QR'));
        await tester.pump();
        expect(find.byKey(const ValueKey('qr-stage')), findsOneWidget);
        expect(find.byType(MobileScanner), findsNothing);
        expect(find.text('Waiting for ID tap...'), findsOneWidget);

        await tester.tap(find.text('Open QR camera'));
        await tester.pump();
        expect(find.byType(MobileScanner), findsOneWidget);
        await tester.tap(find.text('Pause camera to tap ID'));
        await tester.pump();
        expect(find.byType(MobileScanner), findsNothing);

        mockNfc.emitTap('04:AA:BB:CC');
        await tester.pump();

        expect(find.text('Scanned — Marked Present'), findsOneWidget);
        expect(find.text('1 / 1'), findsOneWidget);
        expect(find.text('Maria Clara'), findsOneWidget);
        expect(find.textContaining('24-10002'), findsOneWidget);
        expect(find.byKey(const ValueKey('qr-stage')), findsOneWidget);
        final session = (await repo.getOpenSessionForCourse(course.id))!;
        final logs = await repo.listSessionLogs(session.id);
        expect(logs.single.log.method, CheckInMethod.nfc);

        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();
        expect(find.byType(MobileScanner), findsNothing);
        mockNfc.emitTap('04:AA:BB:CC');
        await tester.pump();
        expect(find.text('Already checked in'), findsOneWidget);

        await tester.tap(find.text('Open QR camera'));
        await tester.pump();
        final qrCode = QrTokenCodec.encode(
          srCode: '24-10002',
          fullName: 'Maria Clara',
          program: 'BS Computer Science',
        );
        tester.widget<MobileScanner>(find.byType(MobileScanner)).onDetect!(
          BarcodeCapture(barcodes: [Barcode(rawValue: qrCode)]),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('QR Check-In'), findsOneWidget);
        expect(find.byType(MobileScanner), findsNothing);
        expect(find.text('Open QR camera'), findsOneWidget);

        await tester.tap(find.text('NFC'));
        await tester.pumpAndSettle();
        expect(find.byType(PvcIdCard3D), findsOneWidget);

        // Tap unknown NFC UID -> Day 1 registration modal
        mockNfc.emitTap('04:99:88:77');
        await tester.pumpAndSettle();

        expect(find.text('Unregistered Card'), findsOneWidget);
        expect(find.byKey(const Key('quick_reg_sr_field')), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('quick_reg_sr_field')),
          '24-10009',
        );
        await tester.enterText(
          find.byKey(const Key('quick_reg_name_field')),
          'Jose Rizal',
        );
        await tester.enterText(
          find.byKey(const Key('quick_reg_prog_field')),
          'BS Computer Science',
        );
        await tester.ensureVisible(
          find.byKey(const Key('quick_reg_submit_btn')),
        );
        await tester.tap(find.byKey(const Key('quick_reg_submit_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Jose Rizal'), findsOneWidget);
        expect(find.text('2 / 2'), findsOneWidget);
      },
    );
  });
}
