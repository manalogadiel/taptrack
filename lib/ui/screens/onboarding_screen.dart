import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/widgets/pin_prompt_dialog.dart';
import 'package:taptrack/ui/widgets/register_student.dart';
import 'package:taptrack/ui/widgets/sculpted_folder.dart';
import 'package:taptrack/ui/widgets/student_registration_fields.dart';
import 'package:taptrack/ui/widgets/taptrack_logo.dart';

/// Role selection and local profile setup for Professor or Student mode.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.repository,
    required this.pinLockService,
    required this.onCompleted,
    this.nfcService,
  });

  final TapTrackRepository repository;
  final PinLockService pinLockService;
  final NfcScannerService? nfcService;
  final void Function(AppRole role, String profileId) onCompleted;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  AppRole? _selectedRole;
  bool _saving = false;
  late final _accounts = _loadAccounts();

  Future<({List<Professor> professors, List<Student> students})>
  _loadAccounts() async {
    final professors = await widget.repository.listProfessors();
    final students = await widget.repository.listStudents(
      localAccountsOnly: true,
    );
    return (professors: professors, students: students);
  }

  Future<void> _openAccount(
    AppRole role,
    String id, {
    Professor? professor,
  }) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (professor != null) {
        final allowed = await PinPromptDialog.verifyWithDialog(
          context,
          widget.pinLockService,
          verifyPin: (pin) async => PinHasher.verifyPin(pin, professor.pinHash),
        );
        if (!allowed || !mounted) return;
      }
      await widget.pinLockService.activateProfile(role, id);
      if (mounted) widget.onCompleted(role, id);
    } catch (_) {
      if (mounted) setState(() => _error = 'Account unavailable');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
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

  String? _error;

  // Professor fields
  final _profNameCtrl = TextEditingController();
  final _profDeptCtrl = TextEditingController(
    text: 'College of Informatics and Computing Sciences',
  );
  final _profEmailCtrl = TextEditingController();
  final _profPinCtrl = TextEditingController();
  bool _seedStarter = false;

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

  Future<void> _submit() async {
    if (_saving || _selectedRole == null) return;
    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      if (_selectedRole == AppRole.professor) {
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

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: tt.accent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: const TapTrackLogo(
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'TapTrack',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 1),
                          Text(
                            'NFC Attendance & Digital ID',
                            style: TextStyle(
                              color: tt.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  if (_selectedRole == null)
                    FutureBuilder(
                      future: _accounts,
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return const Text('Accounts unavailable');
                        }
                        final accounts = snapshot.data;
                        if (accounts == null) {
                          return const LinearProgressIndicator();
                        }
                        if (accounts.professors.isEmpty &&
                            accounts.students.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        final rows = <Widget>[
                          for (final professor in accounts.professors)
                            _savedAccountRow(
                              tt,
                              isDark,
                              professor.name,
                              'Professor',
                              tt.accent,
                              Icons.school_rounded,
                              () => _openAccount(
                                AppRole.professor,
                                professor.id,
                                professor: professor,
                              ),
                            ),
                          for (final student in accounts.students)
                            _savedAccountRow(
                              tt,
                              isDark,
                              student.fullName,
                              'Student',
                              tt.periwinkle,
                              Icons.badge_rounded,
                              student.nfcUid != null &&
                                      widget.nfcService != null
                                  ? _signInStudent
                                  : () => _openAccount(
                                      AppRole.student,
                                      student.id,
                                    ),
                            ),
                        ];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'SAVED ACCOUNTS',
                              style: AppTheme.eyebrow(tt),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              decoration: BoxDecoration(
                                color: tt.surface,
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: tt.cardShadow(isDark: isDark),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Material(
                                type: MaterialType.transparency,
                                child: Column(
                                  children: [
                                    for (var i = 0; i < rows.length; i++) ...[
                                      if (i > 0)
                                        Divider(
                                          height: 1,
                                          thickness: 0.6,
                                          indent: 66,
                                          endIndent: 18,
                                          color: tt.hairline,
                                        ),
                                      rows[i],
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],
                        );
                      },
                    ),
                  Text(
                    _selectedRole == null
                        ? 'Choose how you use this device'
                        : (_selectedRole == AppRole.professor
                              ? 'Professor Setup'
                              : 'Student Digital ID Setup'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 14),
                  if (_selectedRole == null) ...[
                    _RoleChoiceCard(
                      title: 'Professor Mode',
                      subtitle:
                          'Manage courses, scan student school IDs via NFC or QR, and export A4 PDF sheets.',
                      icon: Icons.school_rounded,
                      onTap: () =>
                          setState(() => _selectedRole = AppRole.professor),
                    ),
                    const SizedBox(height: 14),
                    _RoleChoiceCard(
                      title: 'Student Mode',
                      subtitle:
                          'Display a rotating Digital ID QR code for backup attendance check-in.',
                      icon: Icons.badge_rounded,
                      onTap: () =>
                          setState(() => _selectedRole = AppRole.student),
                    ),
                  ] else if (_selectedRole == AppRole.professor) ...[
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
                    _buildFieldLabel(tt, '4-Digit Professor PIN'),
                    TextField(
                      key: const Key('prof_pin_field'),
                      controller: _profPinCtrl,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 4,
                      decoration: const InputDecoration(
                        hintText: 'Used to protect class rosters',
                        counterText: '',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: tt.surface,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: tt.cardShadow(isDark: isDark),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Material(
                        type: MaterialType.transparency,
                        child: SwitchListTile(
                          value: _seedStarter,
                          onChanged: (v) => setState(() => _seedStarter = v),
                          title: const Text(
                            'Include starter sample courses',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            'Preloads CS 3103, IT 2201, and CS 3201',
                            style: TextStyle(
                              color: tt.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                    if (widget.nfcService != null) ...[
                      OutlinedButton.icon(
                        onPressed: _saving ? null : _signInStudent,
                        icon: const Icon(Icons.contactless_rounded, size: 19),
                        label: const Text('Sign in with school ID'),
                      ),
                      const SizedBox(height: 16),
                    ],
                    StudentRegistrationFields(
                      input: _studentInput,
                      keyPrefix: 'stu',
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _error!,
                      style: TextStyle(color: tt.absent, fontSize: 13),
                    ),
                  ],
                  if (_selectedRole != null) ...[
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton(
                        key: const Key('complete_onboarding_btn'),
                        onPressed: _saving ? null : _submit,
                        child: Text(
                          _selectedRole == AppRole.professor
                              ? 'Continue as Professor'
                              : 'Open Digital ID',
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Center(
                      child: TextButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() {
                                _selectedRole = null;
                                _error = null;
                              }),
                        child: Text(
                          'Back to role choice',
                          style: TextStyle(color: tt.textSecondary),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
  }

  Widget _savedAccountRow(
    TapTrackColors colors,
    bool isDark,
    String name,
    String role,
    Color tone,
    IconData icon,
    VoidCallback open,
  ) {
    return InkWell(
      onTap: _saving ? null : open,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            DarkIconMedallion(
              icon: icon,
              size: 38,
              iconSize: 18,
              backgroundColor: isDark ? colors.canvas : colors.surfaceElevated,
              iconColor: tone,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    role,
                    style: TextStyle(color: colors.textSecondary, fontSize: 12),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 20, color: colors.textMuted),
          ],
        ),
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
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _RoleChoiceCard extends StatelessWidget {
  const _RoleChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: tt.surface,
        borderRadius: BorderRadius.circular(22),
        boxShadow: tt.cardShadow(isDark: isDark),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DarkIconMedallion(
                  icon: icon,
                  size: 40,
                  iconSize: 20,
                  backgroundColor: tt.accent.withValues(
                    alpha: isDark ? 0.20 : 0.12,
                  ),
                  iconColor: tt.accent,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: AppTheme.displayFamily,
                          color: tt.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.35,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: TextStyle(
                          color: tt.textSecondary,
                          fontSize: 13,
                          height: 1.38,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right_rounded,
                  color: tt.textMuted,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
