import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/services/qr/qr_token_codec.dart';
import 'package:taptrack/ui/widgets/profile_avatar.dart';
import 'package:taptrack/ui/widgets/sculpted_folder.dart';

/// Displays a student's offline HMAC-rotating Digital ID pass.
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final glow = tt.neutralBloom(isDark: isDark);
    final muted = tt.neutralMutedBase(isDark: isDark);

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 116),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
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
            const SizedBox(height: 18),
            Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                boxShadow: tt.cardShadow(isDark: isDark),
              ),
              child: TonalCardSurface(
                topColor: glow,
                bottomColor: muted,
                borderRadius: BorderRadius.circular(26),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          DarkIconMedallion(
                            icon: Icons.badge_rounded,
                            size: 34,
                            iconSize: 17,
                            backgroundColor: tt.accent.withValues(
                              alpha: isDark ? 0.24 : 0.14,
                            ),
                            iconColor: tt.accent,
                          ),
                          const Spacer(),
                          if (widget.onEditProfile != null &&
                              widget.student.nfcUid != null)
                            IconButton(
                              tooltip: 'Edit profile',
                              onPressed: widget.onEditProfile,
                              style: IconButton.styleFrom(
                                backgroundColor: isDark
                                    ? Colors.white.withValues(alpha: 0.10)
                                    : Colors.black.withValues(alpha: 0.06),
                                foregroundColor: tt.textPrimary,
                              ),
                              icon: const Icon(Icons.edit_outlined, size: 18),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (widget.profilePhoto != null) ...[
                        ProfileAvatar(
                          name: widget.student.fullName,
                          photo: widget.profilePhoto,
                          size: 56,
                        ),
                        const SizedBox(height: 10),
                      ],
                      Text(
                        widget.student.fullName,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: AppTheme.displayFamily,
                          color: tt.textPrimary,
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${widget.student.srCode} • ${widget.student.program}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: tt.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                          boxShadow: tt.cardShadow(isDark: isDark),
                        ),
                        child: QrImageView(
                          data: _token,
                          version: QrVersions.auto,
                          size: 204,
                          backgroundColor: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 18),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _secondsRemaining / 30,
                          minHeight: 5,
                          backgroundColor: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : TapTrackColors.inkOnVibrant.withValues(
                                  alpha: 0.10,
                                ),
                          valueColor: AlwaysStoppedAnimation<Color>(tt.accent),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : TapTrackColors.inkOnVibrant.withValues(
                                  alpha: 0.07,
                                ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          'QR refreshes in ${_secondsRemaining}s',
                          style: TextStyle(
                            color: tt.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.onRegister != null && widget.student.nfcUid == null) ...[
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: widget.onRegister,
                  icon: const Icon(Icons.nfc_rounded),
                  label: const Text('Register School ID'),
                ),
              ),
            ],
            if (widget.onSchoolIdSignIn != null &&
                widget.student.nfcUid == null) ...[
              const SizedBox(height: 4),
              Center(
                child: TextButton(
                  onPressed: widget.onSchoolIdSignIn,
                  child: const Text('Sign in with school ID'),
                ),
              ),
            ],
            const SizedBox(height: 18),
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
    );
  }
}
