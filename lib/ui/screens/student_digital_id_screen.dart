import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/services/qr/qr_token_codec.dart';
import 'package:taptrack/ui/widgets/profile_avatar.dart';

/// Displays a student's offline HMAC-rotating Digital ID QR code.
class StudentDigitalIdScreen extends StatefulWidget {
  const StudentDigitalIdScreen({
    super.key,
    required this.student,
    this.onSettings,
    this.onRegister,
    this.onSchedule,
    this.onEditProfile,
    this.onSchoolIdSignIn,
    this.clock,
    this.profilePhoto,
  });

  final Student student;
  final VoidCallback? onSettings;
  final VoidCallback? onRegister;
  final VoidCallback? onSchedule;
  final VoidCallback? onEditProfile;
  final VoidCallback? onSchoolIdSignIn;
  final DateTime Function()? clock;
  final Uint8List? profilePhoto;

  @override
  State<StudentDigitalIdScreen> createState() => _StudentDigitalIdScreenState();
}

class _StudentDigitalIdScreenState extends State<StudentDigitalIdScreen>
    with WidgetsBindingObserver {
  Timer? _ticker;
  String _token = '';
  int? _lastBucket;
  late int _secondsRemaining;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTicker();
  }

  void _startTicker() {
    _ticker?.cancel();
    _refreshToken();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _refreshToken();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTicker();
    } else {
      _ticker?.cancel();
    }
  }

  @override
  void didUpdateWidget(StudentDigitalIdScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.student != widget.student) {
      _lastBucket = null;
      _refreshToken();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  void _refreshToken() {
    final now = _now();
    final epochSec = now.toUtc().millisecondsSinceEpoch ~/ 1000;
    final remaining = 30 - (epochSec % 30);

    setState(() {
      _secondsRemaining = remaining;
      final bucket = epochSec ~/ 30;
      if (_lastBucket == bucket) return;
      _lastBucket = bucket;
      _token = QrTokenCodec.encode(
        srCode: widget.student.srCode,
        fullName: widget.student.fullName,
        program: widget.student.program,
        now: now,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          child: ListView(
            children: [
              Row(
                children: [
                  Text(
                    'Digital ID',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Spacer(),
                  if (widget.onSchedule != null)
                    IconButton(
                      tooltip: 'Schedule',
                      onPressed: widget.onSchedule,
                      icon: const Icon(Icons.calendar_month_outlined),
                      color: tt.textSecondary,
                    ),
                  if (widget.onSettings != null)
                    TextButton.icon(
                      key: const Key('student_settings_btn'),
                      onPressed: widget.onSettings,
                      icon: const Icon(Icons.settings_outlined, size: 18),
                      label: const Text('Settings'),
                      style: TextButton.styleFrom(
                        foregroundColor: tt.textSecondary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: tt.surfaceElevated,
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Column(
                  children: [
                    if (widget.profilePhoto != null) ...[
                      ProfileAvatar(
                        name: widget.student.fullName,
                        photo: widget.profilePhoto,
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            widget.student.fullName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (widget.onEditProfile != null &&
                            widget.student.nfcUid != null)
                          IconButton(
                            tooltip: 'Edit profile',
                            onPressed: widget.onEditProfile,
                            icon: const Icon(Icons.edit_outlined, size: 20),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.student.srCode} • ${widget.student.program}',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: tt.textSecondary, fontSize: 13),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: QrImageView(
                        data: _token,
                        version: QrVersions.auto,
                        size: 210,
                        backgroundColor: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: _secondsRemaining / 30,
                        minHeight: 5,
                        backgroundColor: tt.surfaceHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(tt.accent),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'QR refreshes in ${_secondsRemaining}s',
                      style: TextStyle(
                        color: tt.textSecondary,
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.onRegister != null &&
                  widget.student.nfcUid == null) ...[
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: widget.onRegister,
                  icon: const Icon(Icons.nfc_rounded),
                  label: const Text('Register School ID'),
                ),
              ],
              if (widget.onSchoolIdSignIn != null &&
                  widget.student.nfcUid == null)
                Center(
                  child: TextButton(
                    onPressed: widget.onSchoolIdSignIn,
                    child: const Text('Sign in with school ID'),
                  ),
                ),
              const SizedBox(height: 22),
              Center(
                child: Text(
                  'Present this QR code to your professor if NFC is unavailable.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: tt.textMuted, fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
