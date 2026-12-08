import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/services/qr/qr_token_codec.dart';
import 'package:taptrack/ui/widgets/pvc_id_card_3d.dart' show PvcIdCard3D;
import 'package:taptrack/ui/widgets/quick_register_sheet.dart';
import 'package:taptrack/ui/widgets/scanner_halo.dart';
import 'package:taptrack/ui/widgets/sliding_selector.dart';

/// Live NFC + QR + Manual attendance scanning view.
class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    required this.repository,
    required this.professor,
    required this.course,
    required this.nfcService,
  });

  final TapTrackRepository repository;
  final Professor professor;
  final Course course;
  final NfcScannerService nfcService;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen>
    with WidgetsBindingObserver {
  bool _qrMode = false;
  bool _qrCameraRequested = false;
  bool _nfcSuspendedForCamera = false;
  bool _cameraFailed = false;
  MobileScannerController? _camera;
  Future<void> _cameraOperation = Future.value();
  SessionRecord? _session;
  NfcHardwareState? _hardware;
  ScannerGlowState _glowState = ScannerGlowState.waiting;
  String _statusLabel = 'Checking NFC...';
  Student? _lastStudent;
  String? _lastStudentMeta;
  int _checkedInCount = 0;
  int _enrolledCount = 0;
  bool _foreground = true;
  bool _closingSession = false;
  bool _handlingModal = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_perform(_initSession));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(widget.nfcService.stopListening());
    final camera = _camera;
    if (camera != null) {
      unawaited(_cameraOperation.whenComplete(camera.dispose));
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _foreground = true;
      unawaited(_startNfc());
      if (!_handlingModal &&
          !_closingSession &&
          _qrCameraRequested &&
          _camera?.value.hasCameraPermission == true) {
        unawaited(_runCamera(true));
      }
    } else if (state == AppLifecycleState.inactive) {
      if (_qrCameraRequested && _camera?.value.hasCameraPermission == true) {
        unawaited(_runCamera(false));
      }
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _foreground = false;
      unawaited(widget.nfcService.stopListening());
    }
  }

  Future<void> _selectMode(int index) async {
    final qr = index == 1;
    if (_busy || _session == null || qr == _qrMode) return;
    if (qr) {
      _camera ??= MobileScannerController(
        autoStart: false,
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
    setState(() {
      _qrMode = qr;
      _qrCameraRequested = qr && _hardware != NfcHardwareState.enabled;
      _glowState = ScannerGlowState.waiting;
      _statusLabel = _qrCameraRequested
          ? 'Scan Student QR'
          : _nfcSuspendedForCamera
          ? 'Checking NFC...'
          : _nfcStatus;
    });
    await _runCamera(_qrCameraRequested, restoreNfc: !_qrCameraRequested);
  }

  Future<void> _openQrCamera() async {
    if (!_qrMode || _busy) return;
    setState(() {
      _qrCameraRequested = true;
      _glowState = ScannerGlowState.waiting;
      _statusLabel = 'Scan Student QR';
    });
    await _runCamera(true);
  }

  Future<void> _pauseQrCamera({bool showWaiting = true}) async {
    setState(() {
      _qrCameraRequested = false;
      if (showWaiting) {
        _glowState = ScannerGlowState.waiting;
        _statusLabel = 'Checking NFC...';
      }
    });
    await _runCamera(false, restoreNfc: true);
  }

  bool get _shouldRunCamera =>
      mounted &&
      _qrCameraRequested &&
      _foreground &&
      !_handlingModal &&
      !_closingSession &&
      _session?.isOpen == true;

  Future<void> _runCamera(bool start, {bool restoreNfc = false}) {
    final camera = _camera;
    if (camera == null) return Future.value();
    _cameraOperation = _cameraOperation.then((_) async {
      if (!mounted) return;
      try {
        if (start) {
          if (!_shouldRunCamera) return;
          // Android can suspend NFC polling while a camera client is active.
          // Release our reader session before opening the camera.
          _nfcSuspendedForCamera = true;
          await widget.nfcService.stopListening();
          if (!_shouldRunCamera) return;
          if (_cameraFailed) setState(() => _cameraFailed = false);
          await camera.start();
        } else {
          await camera.stop();
        }
      } catch (_) {
        if (mounted && _qrCameraRequested) {
          setState(() => _cameraFailed = true);
        }
      } finally {
        if (restoreNfc && mounted && !_qrCameraRequested) {
          if (_nfcSuspendedForCamera && _hardware == NfcHardwareState.enabled) {
            await widget.nfcService.waitForCameraRelease();
          }
          if (mounted && !_qrCameraRequested) {
            _nfcSuspendedForCamera = false;
            await _startNfc();
          }
        }
      }
    });
    return _cameraOperation;
  }

  Future<void> _initSession() async {
    final open = await widget.repository.getOpenSessionForCourse(
      widget.course.id,
    );
    final session =
        open ?? await widget.repository.startSession(widget.course.id);
    if (!mounted) return;
    _session = session;
    await _refreshCounts();
    if (mounted) await _startNfc();
  }

  String get _nfcStatus => switch (_hardware) {
    NfcHardwareState.enabled => 'Waiting for ID tap...',
    NfcHardwareState.disabled => 'NFC is off',
    NfcHardwareState.unsupported => 'NFC unavailable',
    null => 'Checking NFC...',
  };

  bool get _canReadNfc =>
      mounted &&
      _foreground &&
      !_nfcSuspendedForCamera &&
      !_closingSession &&
      _session?.isOpen == true;

  Future<void> _startNfc() async {
    if (!_canReadNfc) return;
    NfcHardwareState hardware;
    try {
      hardware = await widget.nfcService.hardwareState();
      if (!_canReadNfc) return;
      if (hardware == NfcHardwareState.enabled) {
        await widget.nfcService.startListening((uid) {
          if (_canReadNfc) unawaited(_perform(() => _handleNfcUid(uid)));
        });
      } else {
        await widget.nfcService.stopListening();
      }
    } catch (_) {
      hardware = NfcHardwareState.unsupported;
    }
    if (!_canReadNfc) return;
    setState(() {
      _hardware = hardware;
      if (!_qrCameraRequested && _glowState == ScannerGlowState.waiting) {
        _statusLabel = _nfcStatus;
      }
    });
  }

  Future<T?> _withScannerSheet<T>(Future<T?> Function() show) async {
    _handlingModal = true;
    final pauseIosNfc =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    if (pauseIosNfc) await widget.nfcService.stopListening();
    if (_qrMode) await _runCamera(false);
    if (!mounted) return null;
    try {
      return await show();
    } finally {
      _handlingModal = false;
      if (mounted && _qrCameraRequested) {
        await _runCamera(true);
      } else if (mounted && pauseIosNfc) {
        await _startNfc();
      }
    }
  }

  void _triggerScanFeedback({required bool success}) {
    if (success) {
      unawaited(HapticFeedback.heavyImpact());
      unawaited(SystemSound.play(SystemSoundType.click));
    } else {
      unawaited(HapticFeedback.vibrate());
      unawaited(SystemSound.play(SystemSoundType.alert));
    }
  }

  Future<void> _perform(Future<void> Function() action) async {
    if (_busy || !mounted) return;
    _busy = true;
    try {
      await action();
    } catch (_) {
      if (mounted) {
        setState(() {
          _glowState = ScannerGlowState.error;
          _statusLabel = 'Could not complete action';
        });
      }
    } finally {
      _busy = false;
      _handlingModal = false;
    }
  }

  Future<void> _refreshCounts() async {
    final session = _session;
    if (session == null) return;
    final logs = await widget.repository.listSessionLogs(session.id);
    final enrolled = await widget.repository.listStudentsByCourse(
      widget.course.id,
    );
    final checked = logs
        .where((l) => l.log.status != AttendanceStatus.absent)
        .length;
    if (!mounted) return;
    setState(() {
      _checkedInCount = checked;
      _enrolledCount = enrolled.length;
    });
  }

  Future<void> _handleNfcUid(String uid) async {
    final session = _session;
    if (session == null || _handlingModal || !mounted) return;

    final result = await widget.repository.recordNfcTap(
      sessionId: session.id,
      rawUid: uid,
    );
    if (!mounted) return;

    switch (result.status) {
      case TapStatus.checkedIn:
        _triggerScanFeedback(success: true);
        final isLate = result.attendanceStatus == AttendanceStatus.late;
        setState(() {
          _glowState = isLate
              ? ScannerGlowState.late
              : ScannerGlowState.scanned;
          _statusLabel = isLate
              ? 'Scanned — Marked Late'
              : 'Scanned — Marked Present';
          _lastStudent = result.student;
          _lastStudentMeta =
              '${result.student?.srCode ?? ''} • ${isLate ? 'Late' : 'Present'}';
        });
        await _refreshCounts();
        unawaited(
          widget.nfcService.updateIosAlertMessage(
            '${result.student?.fullName ?? 'Student'} • ${isLate ? 'Late' : 'Present'} ($_checkedInCount / $_enrolledCount)',
          ),
        );

      case TapStatus.duplicate:
        _triggerScanFeedback(success: false);
        setState(() {
          _glowState = ScannerGlowState.scanned;
          _statusLabel = 'Already checked in';
          _lastStudent = result.student;
          _lastStudentMeta = '${result.student?.srCode ?? ''} • Already logged';
        });
        unawaited(
          widget.nfcService.updateIosAlertMessage(
            '${result.student?.fullName ?? 'Student'} • Already checked in ($_checkedInCount / $_enrolledCount)',
          ),
        );

      case TapStatus.unregisteredNeedsEnroll:
        _triggerScanFeedback(success: true);
        final existing = result.student;
        if (existing == null) return;
        final enrolled = await widget.repository.enrollAndCheckIn(
          sessionId: session.id,
          courseId: widget.course.id,
          studentId: existing.id,
        );
        if (!mounted) return;
        setState(() {
          _glowState = ScannerGlowState.scanned;
          _statusLabel = 'Enrolled & Checked In';
          _lastStudent = enrolled.student;
          _lastStudentMeta =
              '${enrolled.student?.srCode ?? ''} • Added to roster';
        });
        await _refreshCounts();
        unawaited(
          widget.nfcService.updateIosAlertMessage(
            '${enrolled.student?.fullName ?? 'Student'} • Enrolled ($_checkedInCount / $_enrolledCount)',
          ),
        );

      case TapStatus.unregisteredCard:
        _triggerScanFeedback(success: false);
        setState(() {
          _glowState = ScannerGlowState.error;
          _statusLabel = 'Unregistered Card';
        });
        final regData = await _withScannerSheet(
          () => QuickRegisterSheet.show(context, nfcUid: uid),
        );
        if (!mounted) return;
        if (regData != null) {
          final registered = await widget.repository.registerAndCheckInNfc(
            sessionId: session.id,
            courseId: widget.course.id,
            nfcUid: uid,
            srCode: regData.srCode,
            fullName: regData.fullName,
            nameParts: regData.name,
            program: regData.program,
            section: regData.section,
          );
          if (!mounted) return;
          _triggerScanFeedback(success: true);
          setState(() {
            _glowState = ScannerGlowState.scanned;
            _statusLabel = 'Scanned — Marked Present';
            _lastStudent = registered.student;
            _lastStudentMeta = '${regData.srCode} • Registered';
          });
          await _refreshCounts();
          unawaited(
            widget.nfcService.updateIosAlertMessage(
              '${regData.fullName} • Registered ($_checkedInCount / $_enrolledCount)',
            ),
          );
        }
    }
  }

  void _detectQr(BarcodeCapture capture) {
    if (!_qrCameraRequested || _busy || !mounted) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null && raw.isNotEmpty) {
        unawaited(_perform(() => _recordQr(raw)));
        return;
      }
    }
  }

  Future<void> _recordQr(String raw) async {
    final session = _session;
    if (session == null || !_qrCameraRequested) return;
    final payload = QrTokenCodec.verify(raw);
    if (payload == null) {
      _triggerScanFeedback(success: false);
      setState(() {
        _glowState = ScannerGlowState.error;
        _statusLabel = 'Invalid or expired QR token';
      });
      return;
    }

    final checked = await widget.repository.recordQrCheckIn(
      sessionId: session.id,
      courseId: widget.course.id,
      srCode: payload.srCode,
      fullName: payload.fullName,
      program: payload.program,
      nfcUid: payload.nfcUid,
    );
    if (!mounted) return;
    _triggerScanFeedback(success: checked.status != TapStatus.duplicate);
    setState(() {
      _glowState = ScannerGlowState.scanned;
      _statusLabel = checked.status == TapStatus.duplicate
          ? 'Already checked in'
          : 'Scanned via QR';
      _lastStudent = checked.student;
      _lastStudentMeta = '${payload.srCode} • QR Check-In';
    });
    if (_hardware == NfcHardwareState.enabled) {
      unawaited(_pauseQrCamera(showWaiting: false));
    }
    await _refreshCounts();
  }

  Future<void> _openManualFallback() async {
    final session = _session;
    if (session == null || _handlingModal) return;
    final details = await _withScannerSheet(
      () => showModalBottomSheet<({String sr, String name})>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const _ManualEntrySheet(),
      ),
    );
    if (!mounted || details == null) return;

    final res = await widget.repository.recordManualCheckIn(
      sessionId: session.id,
      courseId: widget.course.id,
      srCode: details.sr,
      fullName: details.name,
    );
    if (!mounted) return;
    setState(() {
      _glowState = ScannerGlowState.scanned;
      _statusLabel = 'Added Manually';
      _lastStudent = res.student;
      _lastStudentMeta = '${details.sr} • Manual';
    });
    await _refreshCounts();
  }

  Future<void> _endSession() async {
    final session = _session;
    if (session == null) return;
    _closingSession = true;

    final SessionSummary summary;
    try {
      await widget.nfcService.stopListening();
      if (_qrMode) await _runCamera(false);
      summary = await widget.repository.closeSession(session.id);
    } catch (_) {
      _closingSession = false;
      if (mounted) {
        await _startNfc();
        if (_qrCameraRequested) await _runCamera(true);
      }
      rethrow;
    }
    _session = summary.session;
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Saved session: ${summary.presentCount} present, '
          '${summary.lateCount} late, ${summary.absentCount} absent.',
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  Widget _viewfinder() => SizedBox(
    key: const ValueKey('qr-stage'),
    width: 246,
    height: 352,
    child: Stack(
      alignment: Alignment.center,
      children: [
        ScannerHalo(
          state: _glowState,
          cornerRadius: 22,
          child: SizedBox.square(
            key: const ValueKey('qr-viewfinder'),
            dimension: 246,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: _qrCameraRequested
                  ? LayoutBuilder(
                      builder: (context, constraints) => MobileScanner(
                        controller: _camera,
                        useAppLifecycleState: false,
                        onDetect: _detectQr,
                        scanWindow: Offset.zero & constraints.biggest,
                        placeholderBuilder: (_) => _cameraFailed
                            ? _cameraRetry()
                            : const Center(child: CircularProgressIndicator()),
                        errorBuilder: (_, _) => _cameraRetry(),
                      ),
                    )
                  : ColoredBox(
                      color: context.tt.surfaceElevated,
                      child: Center(
                        child: FilledButton.tonalIcon(
                          onPressed: _openQrCamera,
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                          label: const Text('Open QR camera'),
                        ),
                      ),
                    ),
            ),
          ),
        ),
        if (_qrCameraRequested && _hardware == NfcHardwareState.enabled)
          Align(
            alignment: Alignment.bottomCenter,
            child: TextButton(
              onPressed: _pauseQrCamera,
              child: const Text('Pause camera to tap ID'),
            ),
          ),
      ],
    ),
  );

  Widget _cameraRetry() => ColoredBox(
    color: context.tt.surfaceElevated,
    child: Center(
      child: TextButton.icon(
        onPressed: () => _runCamera(true),
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Retry Camera'),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dotColor = _glowState.resolve(tt);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      // Clean bare top bar without pill containers
                      Row(
                        children: [
                          IconButton(
                            key: const Key('scanner_back_btn'),
                            icon: const Icon(
                              Icons.arrow_back_ios_new_rounded,
                              size: 20,
                            ),
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          Expanded(
                            child: Text(
                              widget.course.displayLabel,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontFamily: AppTheme.displayFamily,
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.35,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 48,
                            child: Text(
                              '$_checkedInCount / $_enrolledCount',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: tt.textSecondary,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (_enrolledCount > 0) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: LinearProgressIndicator(
                            value: (_checkedInCount / _enrolledCount).clamp(
                              0.0,
                              1.0,
                            ),
                            minHeight: 4,
                            backgroundColor: tt.surfaceElevated,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              tt.accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      SizedBox(
                        width: 246,
                        child: SlidingSelector(
                          labels: const ['NFC', 'QR'],
                          index: _qrMode ? 1 : 0,
                          onSelect: (index) => unawaited(_selectMode(index)),
                        ),
                      ),
                      const Spacer(flex: 1),
                      // Bare 9px glowing dot + plain status text
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            key: const Key('scanner_status_dot'),
                            duration: const Duration(milliseconds: 220),
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: dotColor.withValues(alpha: 0.7),
                                  blurRadius: 10,
                                  spreadRadius: 2,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _statusLabel,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      AnimatedSwitcher(
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 190),
                        layoutBuilder: (current, previous) => Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [if (_qrMode) ...previous, ?current],
                        ),
                        child: _qrMode
                            ? _viewfinder()
                            : GestureDetector(
                                key: const ValueKey('nfc-stage'),
                                onTap: () => unawaited(_startNfc()),
                                child: PvcIdCard3D(glowState: _glowState),
                              ),
                      ),
                      const SizedBox(height: 20),
                      if (_lastStudent != null)
                        Container(
                          width: double.infinity,
                          constraints: const BoxConstraints(maxWidth: 360),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: tt.surface,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: tt.cardShadow(isDark: isDark),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: dotColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _lastStudent!.fullName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: AppTheme.displayFamily,
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.3,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _lastStudentMeta ?? _lastStudent!.srCode,
                                      style: TextStyle(
                                        color: tt.textSecondary,
                                        fontSize: 12.5,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: dotColor.withValues(
                                    alpha: isDark ? 0.20 : 0.14,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  switch (_glowState) {
                                    ScannerGlowState.scanned => 'PRESENT',
                                    ScannerGlowState.late => 'LATE',
                                    ScannerGlowState.error => 'CHECK ID',
                                    ScannerGlowState.waiting => 'READY',
                                  },
                                  style: TextStyle(
                                    fontFamily: AppTheme.displayFamily,
                                    color: dotColor,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Text(
                          _hardware == NfcHardwareState.disabled ||
                                  _hardware == NfcHardwareState.unsupported
                              ? 'Use QR or Manual to check in'
                              : 'Hold student BatStateU ID card against the phone back',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: tt.textMuted, fontSize: 12.5),
                        ),
                      const Spacer(flex: 2),
                      // Two bare icon + short label actions
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          TextButton.icon(
                            key: const Key('scanner_manual_btn'),
                            onPressed: () => _perform(_openManualFallback),
                            icon: const Icon(Icons.edit_note_rounded, size: 20),
                            label: const Text('Manual'),
                            style: TextButton.styleFrom(
                              foregroundColor: tt.textSecondary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: FilledButton.icon(
                          key: const Key('scanner_end_session_btn'),
                          onPressed: () => _perform(_endSession),
                          style: FilledButton.styleFrom(
                            backgroundColor: tt.primaryActionBg,
                            foregroundColor: tt.primaryActionFg,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(26),
                            ),
                          ),
                          icon: const Icon(Icons.check_rounded, size: 20),
                          label: const Text(
                            'End Session',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ManualEntrySheet extends StatefulWidget {
  const _ManualEntrySheet();

  @override
  State<_ManualEntrySheet> createState() => _ManualEntrySheetState();
}

class _ManualEntrySheetState extends State<_ManualEntrySheet> {
  final _srCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();

  @override
  void dispose() {
    _srCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Manual Check-In',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _srCtrl,
              decoration: const InputDecoration(hintText: 'SR Code'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(hintText: 'Student Full Name'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: () {
                  if (_srCtrl.text.trim().isEmpty ||
                      _nameCtrl.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.of(
                    context,
                  ).pop((sr: _srCtrl.text.trim(), name: _nameCtrl.text.trim()));
                },
                style: FilledButton.styleFrom(
                  backgroundColor: tt.primaryActionBg,
                  foregroundColor: tt.primaryActionFg,
                ),
                child: const Text('Mark Present'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
