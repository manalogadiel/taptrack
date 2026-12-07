import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/widgets/register_student.dart';
import 'package:taptrack/ui/widgets/student_registration_fields.dart';
import 'package:taptrack/ui/widgets/taptrack_brand_mark.dart';

/// Minimal account creation screen with a staged visual card selector for
/// Professor Mode vs Student Mode followed by the selected setup form.
class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({
    super.key,
    required this.repository,
    required this.pinLockService,
    required this.onCompleted,
    this.nfcService,
    this.showBackButton = false,
  });

  final TapTrackRepository repository;
  final PinLockService pinLockService;
  final NfcScannerService? nfcService;
  final void Function(AppRole role, String profileId) onCompleted;
  final bool showBackButton;

  @override
  State<CreateAccountScreen> createState() => _CreateAccountScreenState();
}

class _CreateAccountScreenState extends State<CreateAccountScreen> {
  AppRole _stagedRole = AppRole.professor;
  AppRole? _setupRole;
  bool _saving = false;
  String? _error;

  // Professor fields
  final _profNameCtrl = TextEditingController();
  final _profDeptCtrl = TextEditingController(
    text: 'College of Informatics and Computing Sciences',
  );
  final _profEmailCtrl = TextEditingController();
  final _profPinCtrl = TextEditingController();
  bool _seedStarter = false;

  // Student fields
  final _studentInput = StudentRegistrationInput();

  @override
  void dispose() {
    _profNameCtrl.dispose();
    _profDeptCtrl.dispose();
    _profEmailCtrl.dispose();
    _profPinCtrl.dispose();
    _studentInput.dispose();
    super.dispose();
  }

  Future<void> _signInStudent() async {
    final reader = widget.nfcService;
    if (_saving || reader == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final student = await openSchoolIdSignIn(
        context,
        repository: widget.repository,
        reader: reader,
      );
      if (student == null || !mounted) return;
      await widget.pinLockService.activateProfile(AppRole.student, student.id);
      if (mounted) widget.onCompleted(AppRole.student, student.id);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open your profile.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _submit() async {
    if (_saving || _setupRole == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      if (_setupRole == AppRole.professor) {
        final name = _profNameCtrl.text.trim();
        final dept = _profDeptCtrl.text.trim();
        final pin = _profPinCtrl.text.trim();

        if (name.isEmpty || dept.isEmpty) {
          setState(() {
            _saving = false;
            _error = 'Complete all fields';
          });
          return;
        }
        if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
          setState(() {
            _saving = false;
            _error = 'Enter 4 digits';
          });
          return;
        }

        final pinHash = PinHasher.hashPin(pin);
        final prof = await widget.repository.saveProfessor(
          name: name,
          department: dept,
          email: _profEmailCtrl.text.trim().isEmpty
              ? null
              : _profEmailCtrl.text.trim(),
          pinHash: pinHash,
        );
        if (_seedStarter) {
          await widget.repository.seedStarterDataIfEmpty(prof.id);
        }
        await widget.pinLockService.activateProfile(AppRole.professor, prof.id);
        if (!mounted) return;
        widget.onCompleted(AppRole.professor, prof.id);
      } else {
        final program = _studentInput.program.text.trim();
        final error = _studentInput.validate(program);
        if (error != null) {
          setState(() {
            _saving = false;
            _error = error;
          });
          return;
        }

        final srCode = _studentInput.sr.text.trim();
        final existing = await widget.repository.findStudentBySrCode(srCode);
        if (!mounted) return;
        if (existing?.nfcUid != null) {
          setState(() {
            _saving = false;
            _error =
                'This SR code is already saved here. Use Sign in with school ID.';
          });
          return;
        }
        final name = _studentInput.name;
        final student = await widget.repository.createStudentAccount(
          srCode: srCode,
          fullName: name.fullName,
          nameParts: name,
          program: program,
          section: _studentInput.section,
        );
        await widget.pinLockService.activateProfile(
          AppRole.student,
          student.id,
        );
        if (!mounted) return;
        widget.onCompleted(AppRole.student, student.id);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save';
      });
    }
  }

  void _selectStageRole(AppRole role) {
    if (_stagedRole == role) return;
    setState(() {
      _stagedRole = role;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Scaffold(
      body: SafeArea(
        child: _setupRole != null
            ? _buildSetupForm(context, tt)
            : _buildRoleStage(context, tt),
      ),
    );
  }

  Widget _buildRoleStage(BuildContext context, TapTrackColors tt) {
    final isProf = _stagedRole == AppRole.professor;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: math.max(0, constraints.maxHeight - 38),
          ),
          child: IntrinsicHeight(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Minimal top chrome
                Row(
                  children: [
                    if (widget.showBackButton) ...[
                      IconButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(Icons.arrow_back_rounded, size: 20),
                        style: IconButton.styleFrom(
                          backgroundColor: tt.surfaceElevated,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    const TapTrackBrandMark(size: 36),
                    const SizedBox(width: 10),
                    Text(
                      'TapTrack',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                  ],
                ),

                const Spacer(),
                const SizedBox(height: 20),

                Text(
                  'Select Mode',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontSize: 28,
                    letterSpacing: -0.8,
                  ),
                ),

                const SizedBox(height: 26),

                // Minimal Sculptural Staged Card Deck
                _StagedRoleDeck(
                  activeRole: _stagedRole,
                  onSelectRole: _selectStageRole,
                ),

                const SizedBox(height: 24),

                // Clean minimal mode switcher (no capsule pill)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _MinimalRoleTab(
                      key: const Key('stage_tab_professor'),
                      label: 'Professor Mode',
                      selected: isProf,
                      activeColor: const Color(0xFFFF490F),
                      onTap: () => _selectStageRole(AppRole.professor),
                    ),
                    const SizedBox(width: 24),
                    _MinimalRoleTab(
                      key: const Key('stage_tab_student'),
                      label: 'Student Mode',
                      selected: !isProf,
                      activeColor: const Color(0xFF10B981),
                      onTap: () => _selectStageRole(AppRole.student),
                    ),
                  ],
                ),

                const Spacer(flex: 2),
                const SizedBox(height: 24),

                // Clean single CTA
                SizedBox(
                  height: 54,
                  child: FilledButton(
                    key: const Key('role_continue_btn'),
                    onPressed: () => setState(() {
                      _setupRole = _stagedRole;
                      _error = null;
                    }),
                    style: FilledButton.styleFrom(
                      backgroundColor: tt.primaryActionBg,
                      foregroundColor: tt.primaryActionFg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: const Text(
                      'Continue',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSetupForm(BuildContext context, TapTrackColors tt) {
    final isProf = _setupRole == AppRole.professor;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: _saving
                    ? null
                    : () => setState(() {
                        _setupRole = null;
                        _error = null;
                      }),
                icon: const Icon(Icons.arrow_back_rounded, size: 20),
                style: IconButton.styleFrom(
                  backgroundColor: tt.surfaceElevated,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                isProf ? 'Professor Setup' : 'Student Setup',
                style: Theme.of(
                  context,
                ).textTheme.headlineSmall?.copyWith(fontSize: 22),
              ),
            ],
          ),
          const SizedBox(height: 22),
          if (isProf) ...[
            _buildFieldLabel(tt, 'Full Name'),
            TextField(
              key: const Key('prof_name_field'),
              controller: _profNameCtrl,
              decoration: const InputDecoration(
                hintText: 'Prof. Elena Santos',
              ),
            ),
            const SizedBox(height: 14),
            _buildFieldLabel(tt, 'Department'),
            TextField(
              key: const Key('prof_dept_field'),
              controller: _profDeptCtrl,
              decoration: const InputDecoration(
                hintText: 'College / Department',
              ),
            ),
            const SizedBox(height: 14),
            _buildFieldLabel(tt, 'Faculty Email (optional)'),
            TextField(
              controller: _profEmailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'faculty@g.batstate-u.edu.ph',
              ),
            ),
            const SizedBox(height: 14),
            _buildFieldLabel(tt, '4-Digit PIN'),
            TextField(
              key: const Key('prof_pin_field'),
              controller: _profPinCtrl,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              decoration: const InputDecoration(
                hintText: '4 digits',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            Material(
              color: tt.surfaceElevated,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: SwitchListTile(
                value: _seedStarter,
                onChanged: (v) => setState(() => _seedStarter = v),
                title: const Text(
                  'Include sample courses',
                  style: TextStyle(fontSize: 14),
                ),
              ),
            ),
          ] else ...[
            if (widget.nfcService != null) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _saving ? null : _signInStudent,
                  icon: const Icon(Icons.contactless_rounded),
                  label: const Text('Sign in with school ID'),
                ),
              ),
              const SizedBox(height: 16),
            ],
            StudentRegistrationFields(input: _studentInput, keyPrefix: 'stu'),
          ],
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(_error!, style: TextStyle(color: tt.absent, fontSize: 13)),
          ],
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              key: const Key('complete_onboarding_btn'),
              onPressed: _saving ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: tt.primaryActionBg,
                foregroundColor: tt.primaryActionFg,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              child: Text(
                isProf ? 'Create Account' : 'Open Digital ID',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldLabel(TapTrackColors tt, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: TextStyle(
          color: tt.textSecondary,
          fontSize: 12,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// Minimal depth-staged card deck: active card centered in front with clean
/// iconic artwork; inactive card peeks tilted behind and swaps on tap or swipe.
class _StagedRoleDeck extends StatelessWidget {
  const _StagedRoleDeck({
    required this.activeRole,
    required this.onSelectRole,
  });

  final AppRole activeRole;
  final ValueChanged<AppRole> onSelectRole;

  @override
  Widget build(BuildContext context) {
    final isProfActive = activeRole == AppRole.professor;
    final backRole = isProfActive ? AppRole.student : AppRole.professor;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() < 120) return;
        onSelectRole(isProfActive ? AppRole.student : AppRole.professor);
      },
      child: SizedBox(
        height: 316,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = math.min(constraints.maxWidth - 44, 296.0);
            final centerLeft = (constraints.maxWidth - cardWidth) / 2;
            const peekOffset = 28.0;

            return Stack(
              clipBehavior: Clip.none,
              children: [
                // Back peeking card (tappable)
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  top: 22,
                  left: isProfActive
                      ? centerLeft + peekOffset
                      : centerLeft - peekOffset,
                  width: cardWidth,
                  height: 280,
                  child: GestureDetector(
                    onTap: () => onSelectRole(backRole),
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOutCubic,
                      scale: 0.90,
                      child: Transform.rotate(
                        angle: isProfActive ? 0.065 : -0.065,
                        child: Opacity(
                          opacity: 0.58,
                          child: _MinimalStagedCard(
                            role: backRole,
                            isActive: false,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),

                // Front active card
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  top: 6,
                  left: isProfActive ? centerLeft - 6 : centerLeft + 6,
                  width: cardWidth,
                  height: 292,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    child: _MinimalStagedCard(
                      key: ValueKey(activeRole),
                      role: activeRole,
                      isActive: true,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MinimalStagedCard extends StatelessWidget {
  const _MinimalStagedCard({
    super.key,
    required this.role,
    required this.isActive,
  });

  final AppRole role;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final isProf = role == AppRole.professor;
    final gradient = isProf
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFF864A), Color(0xFFFF490F), Color(0xFFD63200)],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF34D399), Color(0xFF0D9488), Color(0xFF0F766E)],
          );
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: gradient,
      ),
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        children: [
          // Clean sculptural emblem (zero busy mini-UI clutter)
          Expanded(
            child: Center(
              child: SizedBox(
                width: 132,
                height: 132,
                child: CustomPaint(
                  painter: isProf
                      ? _ProfessorMinimalPainter()
                      : _StudentMinimalPainter(),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isProf ? 'Professor' : 'Student',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isProf ? 'Scan IDs · Export PDFs' : 'Digital ID · Schedule',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.82),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// Minimal concentric NFC pulse emblem for Professor Mode.
class _ProfessorMinimalPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Soft outer rings
    canvas.drawCircle(
      center,
      size.width * 0.48,
      Paint()..color = Colors.white.withValues(alpha: 0.09),
    );
    canvas.drawCircle(
      center,
      size.width * 0.36,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Frosted center medallion
    canvas.drawCircle(
      center,
      size.width * 0.27,
      Paint()..color = Colors.white,
    );

    // Clean contactless wave arcs in Ember
    final dotCenter = Offset(center.dx - size.width * 0.08, center.dy);
    final ember = const Color(0xFFFF490F);
    canvas.drawCircle(dotCenter, 3.2, Paint()..color = ember);

    final arcPaint = Paint()
      ..color = ember
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    for (final radius in [11.0, 19.0, 27.0]) {
      canvas.drawArc(
        Rect.fromCircle(center: dotCenter, radius: radius),
        -0.72,
        1.44,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Minimal geometric Digital ID card + QR motif for Student Mode.
class _StudentMinimalPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // Subtle soft glow halo
    canvas.drawCircle(
      center,
      size.width * 0.48,
      Paint()..color = Colors.white.withValues(alpha: 0.09),
    );

    // Clean horizontal frosted ID card
    final card = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: center,
        width: size.width * 0.78,
        height: size.height * 0.54,
      ),
      const Radius.circular(18),
    );
    canvas.drawRRect(card, Paint()..color = Colors.white);

    final teal = const Color(0xFF0F766E);
    final left = card.left + 14;
    final top = card.top + 14;

    // Stylized minimalist QR block on left
    final qrFrame = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, top, 38, 38),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      qrFrame,
      Paint()..color = teal.withValues(alpha: 0.12),
    );
    final sqPaint = Paint()..color = teal;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left + 6, top + 6, 10, 10),
        const Radius.circular(2.5),
      ),
      sqPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left + 22, top + 6, 10, 10),
        const Radius.circular(2.5),
      ),
      sqPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left + 6, top + 22, 10, 10),
        const Radius.circular(2.5),
      ),
      sqPaint,
    );
    canvas.drawCircle(Offset(left + 27, top + 27), 4.5, sqPaint);

    // Gold NFC chip + clean minimal lines on right
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left + 48, top + 2, 22, 14),
        const Radius.circular(4),
      ),
      Paint()..color = const Color(0xFFF59E0B),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left + 48, top + 23, 30, 5),
        const Radius.circular(999),
      ),
      Paint()..color = teal.withValues(alpha: 0.30),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left + 48, top + 32, 20, 5),
        const Radius.circular(999),
      ),
      Paint()..color = teal.withValues(alpha: 0.18),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MinimalRoleTab extends StatelessWidget {
  const _MinimalRoleTab({
    super.key,
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: selected ? tt.textPrimary : tt.textMuted,
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            const SizedBox(height: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              height: 2.5,
              width: selected ? 28 : 0,
              decoration: BoxDecoration(
                color: activeColor,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
