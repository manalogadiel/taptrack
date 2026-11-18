import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';

/// Role selection and local profile setup for Professor or Student mode.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.repository,
    required this.pinLockService,
    required this.onCompleted,
  });

  final TapTrackRepository repository;
  final PinLockService pinLockService;
  final void Function(AppRole role, String profileId) onCompleted;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  AppRole? _selectedRole;
  bool _saving = false;
  String? _error;

  // Professor fields
  final _profNameCtrl = TextEditingController();
  final _profDeptCtrl = TextEditingController(
    text: 'College of Informatics and Computing Sciences',
  );
  final _profEmailCtrl = TextEditingController();
  final _profPinCtrl = TextEditingController();
  bool _seedStarter = true;

  // Student fields
  final _stuSrCtrl = TextEditingController();
  final _stuNameCtrl = TextEditingController();
  final _stuProgCtrl = TextEditingController(text: 'BS Computer Science');

  @override
  void dispose() {
    _profNameCtrl.dispose();
    _profDeptCtrl.dispose();
    _profEmailCtrl.dispose();
    _profPinCtrl.dispose();
    _stuSrCtrl.dispose();
    _stuNameCtrl.dispose();
    _stuProgCtrl.dispose();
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
            _error = 'Enter your name and department.';
          });
          return;
        }
        if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
          setState(() {
            _saving = false;
            _error = 'Set a 4-digit PIN for Professor Mode.';
          });
          return;
        }

        await widget.pinLockService.setPin(pin);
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
        await widget.pinLockService.setActiveRole(AppRole.professor);
        await widget.pinLockService.setActiveProfileId(prof.id);
        if (!mounted) return;
        widget.onCompleted(AppRole.professor, prof.id);
      } else {
        final sr = _stuSrCtrl.text.trim();
        final name = _stuNameCtrl.text.trim();
        final prog = _stuProgCtrl.text.trim();

        if (sr.isEmpty || name.isEmpty || prog.isEmpty) {
          setState(() {
            _saving = false;
            _error = 'Fill in SR code, full name, and program.';
          });
          return;
        }

        final student = await widget.repository.saveLocalStudentProfile(
          srCode: sr,
          fullName: name,
          program: prog,
        );
        await widget.pinLockService.setActiveRole(AppRole.student);
        await widget.pinLockService.setActiveProfileId(student.id);
        if (!mounted) return;
        widget.onCompleted(AppRole.student, student.id);
      }
    } catch (err) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save setup: $err';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: tt.accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(
                      Icons.contactless_rounded,
                      color: tt.accentLight,
                      size: 24,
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
                      Text(
                        'NFC Attendance & Digital ID',
                        style: TextStyle(color: tt.textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                _selectedRole == null
                    ? 'Choose how you use this device'
                    : (_selectedRole == AppRole.professor
                          ? 'Professor Setup'
                          : 'Student Digital ID Setup'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 14),
              if (_selectedRole == null) ...[
                _RoleChoiceCard(
                  title: 'Professor Mode',
                  subtitle:
                      'Manage courses, scan student school IDs via NFC or QR, and export A4 PDF sheets.',
                  icon: Icons.school_rounded,
                  accent: tt.accent,
                  onTap: () =>
                      setState(() => _selectedRole = AppRole.professor),
                ),
                const SizedBox(height: 14),
                _RoleChoiceCard(
                  title: 'Student Mode',
                  subtitle:
                      'Display a rotating Digital ID QR code for backup attendance check-in.',
                  icon: Icons.badge_rounded,
                  accent: tt.present,
                  onTap: () => setState(() => _selectedRole = AppRole.student),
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
                const SizedBox(height: 10),
                Material(
                  color: tt.surfaceElevated,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: SwitchListTile(
                    value: _seedStarter,
                    onChanged: (v) => setState(() => _seedStarter = v),
                    title: const Text(
                      'Include starter sample courses',
                      style: TextStyle(fontSize: 14),
                    ),
                    subtitle: Text(
                      'Preloads CS 3103, IT 2201, and CS 3201',
                      style: TextStyle(color: tt.textSecondary, fontSize: 12),
                    ),
                  ),
                ),
              ] else ...[
                _buildFieldLabel(tt, 'SR Code'),
                TextField(
                  key: const Key('stu_sr_field'),
                  controller: _stuSrCtrl,
                  decoration: const InputDecoration(hintText: '24-00001'),
                ),
                const SizedBox(height: 14),
                _buildFieldLabel(tt, 'Full Name'),
                TextField(
                  key: const Key('stu_name_field'),
                  controller: _stuNameCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Juan A. Dela Cruz',
                  ),
                ),
                const SizedBox(height: 14),
                _buildFieldLabel(tt, 'Program'),
                TextField(
                  key: const Key('stu_program_field'),
                  controller: _stuProgCtrl,
                  decoration: const InputDecoration(
                    hintText: 'BS Computer Science',
                  ),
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
                  height: 52,
                  child: FilledButton(
                    key: const Key('complete_onboarding_btn'),
                    onPressed: _saving ? null : _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: tt.primaryActionBg,
                      foregroundColor: tt.primaryActionFg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      _selectedRole == AppRole.professor
                          ? 'Continue as Professor'
                          : 'Open Digital ID',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Center(
                  child: TextButton(
                    onPressed: () => setState(() {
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

class _RoleChoiceCard extends StatelessWidget {
  const _RoleChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Material(
      color: tt.surfaceElevated,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: accent, size: 24),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(color: tt.textSecondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: tt.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
