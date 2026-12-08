import 'dart:async';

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
    late _TestNfc mockNfc;
    late _TestCamera cameraPlatform;
    late Professor prof;
    late Course course;

    setUp(() async {
      db = await AppDatabase.openInMemory();
      repo = TapTrackRepository(db);
      mockNfc = _TestNfc();
      cameraPlatform = _TestCamera();
      final originalPlatform = MobileScannerPlatform.instance;
      MobileScannerPlatform.instance = cameraPlatform;
      addTearDown(() => MobileScannerPlatform.instance = originalPlatform);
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
      expect(find.byKey(const ValueKey('id_portrait_silhouette')), findsOneWidget);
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
        await tester.pumpAndSettle();
        final camera = tester.widget<MobileScanner>(find.byType(MobileScanner));
        expect(camera.controller!.value.isRunning, isTrue);

        final cameraRelease = cameraPlatform.release = Completer<void>();
        final androidRelease = mockNfc.cameraRelease = Completer<void>();
        await tester.tap(find.text('NFC'));
        await tester.pumpAndSettle();
        expect(find.byType(MobileScanner), findsNothing);
        expect(find.text('Checking NFC...'), findsOneWidget);
        mockNfc.emitTap('04:AA:BB:CC');
        await tester.pump();
        expect(find.text('0 / 1'), findsOneWidget);

        cameraRelease.complete();
        await tester.pumpAndSettle();
        expect(find.text('Checking NFC...'), findsOneWidget);
        mockNfc.emitTap('04:AA:BB:CC');
        await tester.pump();
        expect(find.text('0 / 1'), findsOneWidget);

        androidRelease.complete();
        await tester.pumpAndSettle();
        expect(find.text('Waiting for ID tap...'), findsOneWidget);
        await tester.tap(find.text('QR'));
        await tester.pumpAndSettle();
        expect(find.byType(MobileScanner), findsNothing);

        mockNfc.emitTap('04:AA:BB:CC');
        await tester.pumpAndSettle();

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
        await tester.pumpAndSettle();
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

        // Tap unknown NFC UID -> Day 1 compact 2-step registration modal
        mockNfc.emitTap('04:99:88:77');
        await tester.pumpAndSettle();

        expect(find.text('Unregistered Card'), findsOneWidget);
        expect(find.text('Quick Register'), findsOneWidget);
        expect(find.byKey(const Key('quick_reg_first_field')), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('quick_reg_first_field')),
          'Jose',
        );
        await tester.enterText(
          find.byKey(const Key('quick_reg_last_field')),
          'Rizal',
        );
        await tester.tap(find.byKey(const Key('quick_reg_next_btn')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('quick_reg_sr_field')), findsOneWidget);
        for (final entry in {
          'sr': '24-10009',
          'prog': 'BS Computer Science',
          'section': 'Sec A',
        }.entries) {
          final field = find.byKey(Key('quick_reg_${entry.key}_field'));
          await tester.ensureVisible(field);
          await tester.pump();
          await tester.enterText(field, entry.value);
        }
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

class _TestNfc extends MockNfcService {
  Completer<void>? cameraRelease;

  @override
  Future<void> waitForCameraRelease() async => cameraRelease?.future;
}

class _TestCamera extends MobileScannerPlatform {
  Completer<void>? release;

  @override
  Stream<BarcodeCapture?> get barcodesStream => const Stream.empty();

  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();

  @override
  Widget buildCameraView() => const SizedBox.expand();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions startOptions) async =>
      const MobileScannerViewAttributes(
        cameraDirection: CameraFacing.back,
        currentTorchMode: TorchState.off,
        size: Size(640, 480),
      );

  @override
  Future<void> stop() async => release?.future;

  @override
  Future<void> updateScanWindow(Rect? window) async {}

  @override
  Future<void> dispose() async {}
}
