import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';

/// Settings screen for theme mode, 4-digit PIN management, and Student Mode switch.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.repository,
    required this.pinLockService,
    required this.professor,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onSwitchToStudentMode,
  });

  final TapTrackRepository repository;
  final PinLockService pinLockService;
  final Professor professor;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final VoidCallback onSwitchToStudentMode;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _openChangePinDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => _ChangePinDialog(pinLockService: widget.pinLockService),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 112),
        children: [
          Text(
            'Settings',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: tt.surfaceElevated,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: tt.accent.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.person_rounded, color: tt.accentLight),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.professor.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.professor.department,
                        style: TextStyle(color: tt.textSecondary, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Appearance',
            style: TextStyle(
              color: tt.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: tt.surfaceElevated,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                _ThemeChip(
                  label: 'System',
                  selected: widget.themeMode == ThemeMode.system,
                  onTap: () => widget.onThemeModeChanged(ThemeMode.system),
                ),
                _ThemeChip(
                  label: 'Dark',
                  selected: widget.themeMode == ThemeMode.dark,
                  onTap: () => widget.onThemeModeChanged(ThemeMode.dark),
                ),
                _ThemeChip(
                  label: 'Light',
                  selected: widget.themeMode == ThemeMode.light,
                  onTap: () => widget.onThemeModeChanged(ThemeMode.light),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Security & Mode',
            style: TextStyle(
              color: tt.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: tt.surfaceElevated,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.pin_rounded),
                  title: const Text('Change Professor PIN'),
                  subtitle: Text(
                    '4-digit local access PIN',
                    style: TextStyle(color: tt.textSecondary, fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _openChangePinDialog,
                ),
                ListTile(
                  leading: const Icon(Icons.qr_code_2_rounded),
                  title: const Text('Switch to Student Digital ID'),
                  subtitle: Text(
                    'Display rotating student check-in QR',
                    style: TextStyle(color: tt.textSecondary, fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: widget.onSwitchToStudentMode,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tt.surfaceElevated,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.nfc_rounded, color: tt.accentLight, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'School IDs use read-only hardware UID scanning (NfcA / MIFARE Classic on Android). Never formats or writes card sectors.',
                    style: TextStyle(color: tt.textSecondary, fontSize: 12.5),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 38,
          decoration: BoxDecoration(
            color: selected ? tt.surfaceHighest : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? tt.textPrimary : tt.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}


class _ChangePinDialog extends StatefulWidget {
  const _ChangePinDialog({required this.pinLockService});

  final PinLockService pinLockService;

  @override
  State<_ChangePinDialog> createState() => _ChangePinDialogState();
}

class _ChangePinDialogState extends State<_ChangePinDialog> {
  final _pinCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return AlertDialog(
      backgroundColor: tt.surface,
      title: const Text('Update Professor PIN'),
      content: TextField(
        controller: _pinCtrl,
        keyboardType: TextInputType.number,
        obscureText: true,
        maxLength: 4,
        decoration: InputDecoration(
          hintText: 'New 4-digit PIN',
          counterText: '',
          errorText: _error,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text('Cancel', style: TextStyle(color: tt.textSecondary)),
        ),
        FilledButton(
          onPressed: () async {
            final next = _pinCtrl.text.trim();
            if (!RegExp(r'^\d{4}$').hasMatch(next)) {
              setState(() => _error = 'Enter 4 digits');
              return;
            }
            await widget.pinLockService.setPin(next);
            if (context.mounted) Navigator.of(context).pop();
          },
          child: const Text('Save PIN'),
        ),
      ],
    );
  }
}
