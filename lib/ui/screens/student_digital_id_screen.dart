import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/services/qr/qr_token_codec.dart';

/// Displays a student's offline HMAC-rotating Digital ID QR code.
class StudentDigitalIdScreen extends StatefulWidget {
  const StudentDigitalIdScreen({
    super.key,
    required this.student,
    this.onRegister,
    this.clock,
  });

  final Student student;
  final VoidCallback? onRegister;
  final DateTime Function()? clock;

  @override
  State<StudentDigitalIdScreen> createState() => _StudentDigitalIdScreenState();
}

class _StudentDigitalIdScreenState extends State<StudentDigitalIdScreen> {
  Timer? _ticker;
  late String _token;
  late int _secondsRemaining;
  int? _tokenBucket;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _refreshToken();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _refreshToken();
    });
  }

  @override
  void didUpdateWidget(StudentDigitalIdScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.student != widget.student) _refreshToken(force: true);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _refreshToken({bool force = false}) {
    final now = _now();
    final epochSec = now.toUtc().millisecondsSinceEpoch ~/ 1000;
    final remaining = 30 - (epochSec % 30);

    setState(() {
      _secondsRemaining = remaining;
      final bucket = epochSec ~/ 30;
      if (force || _tokenBucket != bucket) {
        _tokenBucket = bucket;
        _token = QrTokenCodec.encode(
          srCode: widget.student.srCode,
          fullName: widget.student.fullName,
          program: widget.student.program,
          now: now,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: ListView(
          padding: const EdgeInsets.only(bottom: 88),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Digital ID',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    gradient: tt.cardSheen,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Column(
                    children: [
                      Text(
                        widget.student.fullName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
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
                        'Refreshes in ${_secondsRemaining}s',
                        style: TextStyle(
                          color: tt.textSecondary,
                          fontSize: 12,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.onRegister != null) ...[
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: widget.onRegister,
                      icon: const Icon(Icons.nfc_rounded),
                      label: Text(
                        widget.student.nfcUid == null
                            ? 'Register School ID'
                            : 'School ID Linked',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
