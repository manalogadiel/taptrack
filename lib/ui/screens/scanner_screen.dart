import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/services/qr/qr_token_codec.dart';
import 'package:taptrack/ui/widgets/pvc_id_card_3d.dart';
import 'package:taptrack/ui/widgets/quick_register_sheet.dart';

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

class _ScannerScreenState extends State<ScannerScreen> {
  SessionRecord? _session;
  NfcHardwareState? _hardware;
  ScannerGlowState _glowState = ScannerGlowState.waiting;
  String _statusLabel = 'Checking NFC...';
  Student? _lastStudent;
  String? _lastStudentMeta;
  int _checkedInCount = 0;
  int _enrolledCount = 0;
  bool _handlingModal = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_perform(_initSession));
  }

  @override
  void dispose() {
    widget.nfcService.stopListening();
    super.dispose();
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
    final hardware = await widget.nfcService.hardwareState();
    if (!mounted) return;
    setState(() {
      _hardware = hardware;
      _statusLabel = switch (hardware) {
        NfcHardwareState.enabled => 'Waiting for ID tap...',
        NfcHardwareState.disabled => 'NFC is off',
        NfcHardwareState.unsupported => 'NFC unavailable',
      };
    });
    if (hardware == NfcHardwareState.enabled) {
      await widget.nfcService.startListening((uid) {
        unawaited(_perform(() => _handleNfcUid(uid)));
      });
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
        final isLate = result.attendanceStatus == AttendanceStatus.late;
        setState(() {
          _glowState = ScannerGlowState.scanned;
          _statusLabel = isLate
              ? 'Scanned — Marked Late'
              : 'Scanned — Marked Present';
          _lastStudent = result.student;
          _lastStudentMeta =
              '${result.student?.srCode ?? ''} • ${isLate ? 'Late' : 'Present'}';
        });
        await _refreshCounts();

      case TapStatus.duplicate:
        setState(() {
          _glowState = ScannerGlowState.scanned;
          _statusLabel = 'Already checked in';
          _lastStudent = result.student;
          _lastStudentMeta = '${result.student?.srCode ?? ''} • Already logged';
        });

      case TapStatus.unregisteredNeedsEnroll:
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

      case TapStatus.unregisteredCard:
        _handlingModal = true;
        setState(() {
          _glowState = ScannerGlowState.error;
          _statusLabel = 'Unregistered Card';
        });
        final regData = await QuickRegisterSheet.show(
          context,
          nfcUid: uid,
          section: widget.course.section,
        );
        _handlingModal = false;
        if (!mounted) return;
        if (regData != null) {
          final registered = await widget.repository.registerAndCheckInNfc(
            sessionId: session.id,
            courseId: widget.course.id,
            nfcUid: uid,
            srCode: regData.srCode,
            fullName: regData.fullName,
            program: regData.program,
            section: regData.section,
          );
          if (!mounted) return;
          setState(() {
            _glowState = ScannerGlowState.scanned;
            _statusLabel = 'Scanned — Marked Present';
            _lastStudent = registered.student;
            _lastStudentMeta = '${regData.srCode} • Registered';
          });
          await _refreshCounts();
        }
    }
  }

  Future<void> _openQrFallback() async {
    final session = _session;
    if (session == null || _handlingModal) return;
    _handlingModal = true;
    final raw = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _QrCameraSheet(),
    );
    _handlingModal = false;
    if (!mounted || raw == null || raw.isEmpty) return;

    final payload = QrTokenCodec.verify(raw);
    if (payload == null) {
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
    setState(() {
      _glowState = ScannerGlowState.scanned;
      _statusLabel = 'Scanned via QR';
      _lastStudent = checked.student;
      _lastStudentMeta = '${payload.srCode} • QR Check-In';
    });
    await _refreshCounts();
  }

  Future<void> _openManualFallback() async {
    final session = _session;
    if (session == null || _handlingModal) return;
    _handlingModal = true;
    final submitted = await showModalBottomSheet<({String sr, String name})>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ManualEntrySheet(),
    );
    _handlingModal = false;
    if (!mounted || submitted == null) return;

    final res = await widget.repository.recordManualCheckIn(
      sessionId: session.id,
      courseId: widget.course.id,
      srCode: submitted.sr,
      fullName: submitted.name,
    );
    if (!mounted) return;
    setState(() {
      _glowState = ScannerGlowState.scanned;
      _statusLabel = 'Added Manually';
      _lastStudent = res.student;
      _lastStudentMeta = '${submitted.sr} • Manual';
    });
    await _refreshCounts();
  }

  Future<void> _endSession() async {
    final session = _session;
    if (session == null) return;
    await widget.nfcService.stopListening();

    final summary = await widget.repository.closeSession(session.id);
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

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final dotColor = switch (_glowState) {
      ScannerGlowState.waiting => tt.accent,
      ScannerGlowState.scanned => tt.present,
      ScannerGlowState.error => tt.absent,
    };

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
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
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
                      PvcIdCard3D(glowState: _glowState),
                      const SizedBox(height: 20),
                      if (_lastStudent != null)
                        Column(
                          children: [
                            Text(
                              _lastStudent!.fullName,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _lastStudentMeta ?? _lastStudent!.srCode,
                              style: TextStyle(
                                color: tt.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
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
                            key: const Key('scanner_qr_btn'),
                            onPressed: () => _perform(_openQrFallback),
                            icon: const Icon(
                              Icons.qr_code_scanner_rounded,
                              size: 19,
                            ),
                            label: const Text('QR'),
                            style: TextButton.styleFrom(
                              foregroundColor: tt.textSecondary,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                            ),
                          ),
                          const SizedBox(width: 24),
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

class _QrCameraSheet extends StatefulWidget {
  const _QrCameraSheet();

  @override
  State<_QrCameraSheet> createState() => _QrCameraSheetState();
}

class _QrCameraSheetState extends State<_QrCameraSheet> {
  final MobileScannerController _scannerController = MobileScannerController();
  bool _popped = false;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SizedBox(
        height: 420,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Scan Digital ID QR',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: MobileScanner(
                    controller: _scannerController,
                    onDetect: (capture) {
                      if (_popped) return;
                      for (final barcode in capture.barcodes) {
                        final raw = barcode.rawValue;
                        if (raw != null && raw.isNotEmpty) {
                          _popped = true;
                          Navigator.of(context).pop(raw);
                          break;
                        }
                      }
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
