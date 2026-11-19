import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/services/qr/qr_token_codec.dart';
import 'package:taptrack/ui/widgets/pvc_id_card_3d.dart';
import 'package:taptrack/ui/widgets/quick_register_sheet.dart';
import 'package:taptrack/ui/widgets/sliding_selector.dart';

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
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final _breath = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );
  late final _flare = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
  );
  late final _camera = MobileScannerController(
    autoStart: false,
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.noDuplicates,
  );

  SessionRecord? _session;
  Student? _lastStudent;
  NfcHardwareState? _nfc;
  ScannerGlowState _glow = ScannerGlowState.waiting;
  bool _qr = false;
  bool _cameraCreated = false;
  Future<void> _cameraOperation = Future.value();
  bool _cameraFailed = false;
  static final _stageSpring = SpringSimulation(
    const SpringDescription(mass: 1, stiffness: 600, damping: 37),
    0,
    1,
    0,
  );
  bool _busy = false;
  bool _closing = false;
  bool _readerError = false;
  bool _sessionError = false;
  int _hardwareRequest = 0;
  int _checkedIn = 0;
  int _enrolled = 0;
  String? _result;
  Timer? _reset;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_initialize());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _breath.stop();
      _flare.stop();
    } else if (!_breath.isAnimating) {
      _breath.repeat();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_session == null || _closing) return;
    if (_qr) {
      if (state == AppLifecycleState.resumed &&
          !_busy &&
          _camera.value.hasCameraPermission) {
        unawaited(_runCamera(true));
      } else if (state == AppLifecycleState.inactive &&
          _camera.value.hasCameraPermission) {
        unawaited(_runCamera(false));
      }
      return;
    }
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkReader());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _hardwareRequest++;
      unawaited(widget.nfcService.stopListening());
    }
  }

  Future<void> _runCamera(bool run) {
    _cameraOperation = _cameraOperation.then((_) async {
      if (!_cameraCreated || !mounted) return;
      try {
        if (run) {
          if (!_qr || _closing) return;
          if (_cameraFailed) setState(() => _cameraFailed = false);
          await _camera.start();
        } else {
          await _camera.stop();
        }
      } catch (_) {
        if (mounted && _qr) setState(() => _cameraFailed = true);
      }
    });
    return _cameraOperation;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reset?.cancel();
    _breath.dispose();
    _flare.dispose();
    if (_cameraCreated) {
      unawaited(_cameraOperation.whenComplete(_camera.dispose));
    }
    unawaited(widget.nfcService.stopListening());
    super.dispose();
  }

  Future<void> _initialize() async {
    try {
      final session =
          await widget.repository.getOpenSessionForCourse(widget.course.id) ??
          await widget.repository.startSession(widget.course.id);
      if (!mounted) return;
      setState(() {
        _session = session;
        _sessionError = false;
      });
      await _refreshCounts();
      if (mounted) await _checkReader();
    } catch (_) {
      if (mounted) setState(() => _sessionError = true);
    }
  }

  Future<void> _checkReader() async {
    if (_qr || _closing || !mounted) return;
    final request = ++_hardwareRequest;
    setState(() {
      _nfc = null;
      _readerError = false;
    });
    try {
      await widget.nfcService.stopListening();
      final state = await widget.nfcService.hardwareState();
      if (!mounted || request != _hardwareRequest) return;
      if (state == NfcHardwareState.enabled) {
        await widget.nfcService.startListening(
          (uid) => unawaited(_recordNfc(uid)),
        );
      }
      if (mounted && request == _hardwareRequest) setState(() => _nfc = state);
    } catch (_) {
      if (mounted && request == _hardwareRequest) {
        setState(() => _readerError = true);
      }
    }
  }

  Future<void> _selectMode(int index) async {
    final qr = index == 1;
    if (qr == _qr || _busy || _closing || _session == null) return;
    _hardwareRequest++;
    _reset?.cancel();
    setState(() {
      _qr = qr;
      if (qr) _cameraCreated = true;
      _result = null;
      _glow = ScannerGlowState.waiting;
    });
    if (qr) {
      await widget.nfcService.stopListening();
      await _runCamera(true);
    } else {
      await _runCamera(false);
      if (mounted && !_qr) await _checkReader();
    }
  }

  Future<void> _refreshCounts() async {
    final logs = await widget.repository.listSessionLogs(_session!.id);
    final students = await widget.repository.listStudentsByCourse(
      widget.course.id,
    );
    if (mounted) {
      setState(() {
        _checkedIn = logs
            .where((row) => row.log.status != AttendanceStatus.absent)
            .length;
        _enrolled = students.length;
      });
    }
  }

  Future<void> _process(
    Future<TapResult?> Function(SessionRecord) action,
  ) async {
    final session = _session;
    if (session == null || _busy || _closing || !mounted) return;
    setState(() => _busy = true);
    try {
      final result = await action(session);
      if (!mounted || result == null) return;
      final late = result.attendanceStatus == AttendanceStatus.late;
      _showResult(
        result.status == TapStatus.duplicate
            ? 'Already checked in'
            : (late ? 'Marked Late' : 'Marked Present'),
        late ? ScannerGlowState.late : ScannerGlowState.scanned,
        result.student,
      );
      await _refreshCounts();
    } on StateError {
      if (mounted) _showResult('Check-in conflict', ScannerGlowState.error);
    } catch (_) {
      if (mounted) _showResult('Check-in failed', ScannerGlowState.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showResult(String message, ScannerGlowState glow, [Student? student]) {
    _reset?.cancel();
    setState(() {
      _result = message;
      _glow = glow;
      if (student != null) _lastStudent = student;
    });
    if (!MediaQuery.disableAnimationsOf(context)) {
      unawaited(_flare.forward(from: 0));
    }
    if (glow != ScannerGlowState.error) {
      unawaited(HapticFeedback.selectionClick());
    }
    _reset = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _result = null;
          _glow = ScannerGlowState.waiting;
        });
      }
    });
  }

  Future<void> _recordNfc(String uid) async {
    if (!mounted || _qr || _nfc != NfcHardwareState.enabled) return;
    await _process((session) async {
      final result = await widget.repository.recordNfcTap(
        sessionId: session.id,
        rawUid: uid,
      );
      if (!mounted) return null;
      if (result.status == TapStatus.unregisteredNeedsEnroll &&
          result.student != null) {
        return widget.repository.enrollAndCheckIn(
          sessionId: session.id,
          courseId: widget.course.id,
          studentId: result.student!.id,
        );
      }
      if (result.status != TapStatus.unregisteredCard) return result;
      _showResult('Unregistered Card', ScannerGlowState.error);
      final data = await QuickRegisterSheet.show(
        context,
        nfcUid: uid,
        section: widget.course.section,
      );
      if (!mounted || data == null) return null;
      return widget.repository.registerAndCheckInNfc(
        sessionId: session.id,
        courseId: widget.course.id,
        nfcUid: uid,
        srCode: data.srCode,
        fullName: data.fullName,
        program: data.program,
        section: data.section,
      );
    });
  }

  void _detectQr(BarcodeCapture capture) {
    if (!_qr || !mounted || _session == null || _busy || _closing) return;
    final raw = capture.barcodes.firstOrNull?.rawValue;
    if (raw == null) return;
    final payload = QrTokenCodec.verify(raw);
    if (payload == null) {
      _showResult('Invalid or expired QR', ScannerGlowState.error);
      return;
    }
    unawaited(
      _process(
        (session) => widget.repository.recordQrCheckIn(
          sessionId: session.id,
          courseId: widget.course.id,
          srCode: payload.srCode,
          fullName: payload.fullName,
          program: payload.program,
        ),
      ),
    );
  }

  Future<void> _manual() => _process((session) async {
    if (_qr) await _runCamera(false);
    if (!mounted) return null;
    try {
      final value = await showModalBottomSheet<({String sr, String name})>(
        context: context,
        isScrollControlled: true,
        builder: (_) => const _ManualEntrySheet(),
      );
      if (value == null || !mounted) return null;
      return await widget.repository.recordManualCheckIn(
        sessionId: session.id,
        courseId: widget.course.id,
        srCode: value.sr,
        fullName: value.name,
      );
    } finally {
      if (mounted && _qr) await _runCamera(true);
    }
  });

  Future<void> _endSession() async {
    final session = _session;
    if (session == null || _busy || _closing) return;
    setState(() => _closing = true);
    try {
      await widget.nfcService.stopListening();
      if (_qr) await _runCamera(false);
      final summary = await widget.repository.closeSession(session.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${summary.presentCount} present, ${summary.lateCount} late, ${summary.absentCount} absent',
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() => _closing = false);
      _showResult('Could not end session', ScannerGlowState.error);
      if (_qr && _cameraCreated) {
        await _runCamera(true);
      } else {
        await _checkReader();
      }
    }
  }

  String get _nfcStatus {
    if (_sessionError) return 'Session unavailable';
    if (_session == null) return 'Opening session';
    if (_readerError) return 'Reader unavailable';
    return switch (_nfc) {
      NfcHardwareState.enabled => 'Ready — Tap ID Card',
      NfcHardwareState.disabled => 'NFC is off',
      NfcHardwareState.unsupported => 'NFC unavailable',
      null => 'Checking NFC',
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tt;
    final reduced = MediaQuery.disableAnimationsOf(context);
    final unavailable =
        !_qr &&
        (_readerError ||
            _nfc == NfcHardwareState.disabled ||
            _nfc == NfcHardwareState.unsupported);
    final glowState = unavailable && _result == null
        ? ScannerGlowState.late
        : _glow;
    final glow = glowState.color;
    final stage = _qr
        ? _cameraStage()
        : FittedBox(
            key: const ValueKey('nfc-stage'),
            fit: BoxFit.scaleDown,
            child: PvcIdCard3D(
              glowState: glowState,
              student: _lastStudent,
              motion: reduced ? null : Listenable.merge([_breath, _flare]),
              intensity: () => _lightIntensity(glowState, reduced),
            ),
          );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.course.displayLabel),
        leading: IconButton(
          key: const Key('scanner_back_btn'),
          tooltip: 'Back',
          onPressed: _busy || _closing
              ? null
              : () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(
            children: [
              SlidingSelector(
                labels: const ['NFC', 'QR'],
                index: _qr ? 1 : 0,
                onSelect: (index) => unawaited(_selectMode(index)),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_breath, _flare]),
                        builder: (context, _) => DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              radius: .56,
                              colors: [
                                glow.withValues(
                                  alpha:
                                      .29 * _lightIntensity(glowState, reduced),
                                ),
                                glow.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    AnimatedSwitcher(
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.center,
                        children: [if (_qr) ...previous, ?current],
                      ),
                      duration: reduced
                          ? Duration.zero
                          : const Duration(milliseconds: 250),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: animation.drive(
                            Tween(begin: .97, end: 1.0).chain(
                              CurveTween(
                                curve: _ScannerSpringCurve(_stageSpring),
                              ),
                            ),
                          ),
                          child: child,
                        ),
                      ),
                      child: stage,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (_qr)
                ValueListenableBuilder(
                  valueListenable: _camera,
                  builder: (context, state, _) => _status(
                    _result ??
                        ((state.error != null || _cameraFailed)
                            ? 'Camera unavailable'
                            : state.isRunning
                            ? 'Ready — Scan Student QR'
                            : 'Opening camera'),
                    state.error == null && !_cameraFailed
                        ? glow
                        : ScannerGlowState.error.color,
                  ),
                )
              else
                _status(_result ?? _nfcStatus, glow),
              if (unavailable)
                Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    TextButton(
                      onPressed: () => _selectMode(1),
                      child: const Text('Switch to QR'),
                    ),
                    TextButton(
                      onPressed: _checkReader,
                      child: const Text('Recheck'),
                    ),
                  ],
                ),
              if (_sessionError)
                TextButton(onPressed: _initialize, child: const Text('Retry')),
              if (_lastStudent != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _lastStudent!.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: colors.textSecondary),
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                '$_checkedIn / $_enrolled checked in',
                style: const TextStyle(
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              TextButton.icon(
                key: const Key('scanner_manual_btn'),
                onPressed: _busy || _closing || _session == null
                    ? null
                    : _manual,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Manual'),
              ),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  key: const Key('scanner_end_session_btn'),
                  onPressed: _busy || _closing || _session == null
                      ? null
                      : _endSession,
                  child: Text(_closing ? 'Ending Session' : 'End Session'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  double _lightIntensity(ScannerGlowState state, bool reduced) {
    if (reduced) return .8;
    if (state == ScannerGlowState.waiting) {
      return .77 + .16 * math.sin(_breath.value * 2 * math.pi);
    }
    return .79 +
        .21 *
            math
                .sin(math.pi * Curves.easeOutBack.transform(_flare.value))
                .abs();
  }

  Widget _status(String text, Color color) => Semantics(
    liveRegion: true,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _breath,
          builder: (context, _) => Opacity(
            opacity: _lightIntensity(
              _glow,
              MediaQuery.disableAnimationsOf(context),
            ).clamp(0, 1),
            child: Icon(
              Icons.circle,
              key: const Key('scanner_status_dot'),
              size: 8,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  Widget _cameraStage() => LayoutBuilder(
    key: const ValueKey('qr-stage'),
    builder: (context, constraints) {
      final side = math
          .min(300.0, math.min(constraints.maxHeight, constraints.maxWidth) - 6)
          .clamp(0.0, 300.0);
      final frame = Rect.fromCenter(
        center: Offset(side / 2, side / 2),
        width: side * .7,
        height: side * .7,
      );
      return SizedBox.square(
        dimension: side,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: MobileScanner(
            controller: _camera,
            useAppLifecycleState: false,
            placeholderBuilder: (context) => ColoredBox(
              color: context.tt.surface,
              child: _cameraFailed
                  ? Center(
                      child: TextButton(
                        onPressed: () => _runCamera(true),
                        child: const Text('Retry Camera'),
                      ),
                    )
                  : const Center(child: CircularProgressIndicator()),
            ),
            onDetect: _detectQr,
            scanWindow: frame,
            errorBuilder: (context, error) => ColoredBox(
              color: context.tt.surface,
              child: Center(
                child: TextButton.icon(
                  onPressed: () => _runCamera(true),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Retry Camera'),
                ),
              ),
            ),
            overlayBuilder: (context, constraints) => IgnorePointer(
              child: Center(
                child: Container(
                  width: frame.width,
                  height: frame.height,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white70, width: 2),
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _ScannerSpringCurve extends Curve {
  const _ScannerSpringCurve(this.simulation);
  final SpringSimulation simulation;

  @override
  double transformInternal(double t) => simulation.x(t * .25);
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
                child: const Text('Check In'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
