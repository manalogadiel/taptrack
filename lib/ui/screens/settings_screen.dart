import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/sync/cloud_registration_sync_service.dart';
import 'package:taptrack/ui/widgets/pin_prompt_dialog.dart';

/// Settings for appearance, registration sync, and local accounts.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.repository,
    required this.pinLockService,
    this.professor,
    this.student,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onLogout,
    this.cloud,
    this.syncResult,
    this.onSyncChanged,
  }) : assert((professor == null) != (student == null));

  final TapTrackRepository repository;
  final PinLockService pinLockService;
  final Professor? professor;
  final Student? student;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final VoidCallback onLogout;
  final CloudRegistrationSyncService? cloud;
  final RegistrationSyncResult? syncResult;
  final VoidCallback? onSyncChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _changePin(BuildContext context) async {
    final saved = await widget.repository.findProfessorById(
      widget.professor!.id,
    );
    if (saved == null || !context.mounted) return;
    final verified = await PinPromptDialog.verifyWithDialog(
      context,
      widget.pinLockService,
      title: 'Current PIN',
      verifyPin: (pin) async => PinHasher.verifyPin(pin, saved.pinHash),
    );
    if (!verified || !context.mounted) return;
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => const _NewPinDialog(),
    );
    if (pin != null) {
      await widget.repository.updateProfessorPin(
        saved.id,
        PinHasher.hashPin(pin),
      );
    }
  }

  Future<void> _syncSettings(BuildContext context) async {
    final id = widget.professor?.id ?? widget.student!.id;
    final connection = await widget.cloud!.connection(id);
    if (!context.mounted) return;
    final edited = await showDialog<({CloudRegistrationConnection? value})>(
      context: context,
      builder: (_) => _SyncDialog(connection: connection),
    );
    if (edited == null) return;
    await widget.cloud!.configure(id, edited.value);
    widget.onSyncChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 112),
        children: [
          Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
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
                        widget.professor?.name ?? widget.student!.fullName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.professor?.department ?? widget.student!.program,
                        style: TextStyle(
                          color: tt.textSecondary,
                          fontSize: 12.5,
                        ),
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
                if (widget.professor != null)
                  ListTile(
                    leading: const Icon(Icons.pin_rounded),
                    title: const Text('Change Professor PIN'),
                    subtitle: Text(
                      '4-digit local access PIN',
                      style: TextStyle(color: tt.textSecondary, fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _changePin(context),
                  ),
                if (widget.cloud != null)
                  ListTile(
                    leading: const Icon(Icons.cloud_outlined),
                    title: const Text('Registration Sync'),
                    subtitle: Text(switch (widget.syncResult) {
                      RegistrationSyncResult.synced => 'Up to date',
                      RegistrationSyncResult.offline => 'Waiting for internet',
                      RegistrationSyncResult.needsAttention =>
                        'Check sync settings',
                      _ => 'Set up sync',
                    }),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => _syncSettings(context),
                  ),
                ListTile(
                  leading: const Icon(Icons.logout_rounded),
                  title: const Text('Log Out'),
                  onTap: widget.onLogout,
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

class _NewPinDialog extends StatefulWidget {
  const _NewPinDialog();

  @override
  State<_NewPinDialog> createState() => _NewPinDialogState();
}

class _NewPinDialogState extends State<_NewPinDialog> {
  final _pin = TextEditingController();

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New PIN'),
    content: TextField(
      controller: _pin,
      obscureText: true,
      maxLength: 4,
      onChanged: (_) => setState(() {}),
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        labelText: '4-digit PIN',
        counterText: '',
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: RegExp(r'^\d{4}$').hasMatch(_pin.text)
            ? () => Navigator.pop(context, _pin.text)
            : null,
        child: const Text('Save PIN'),
      ),
    ],
  );
}

class _SyncDialog extends StatefulWidget {
  const _SyncDialog({this.connection});
  final CloudRegistrationConnection? connection;

  @override
  State<_SyncDialog> createState() => _SyncDialogState();
}

class _SyncDialogState extends State<_SyncDialog> {
  late final _url = TextEditingController(
    text: widget.connection?.endpoint.toString(),
  );
  final _token = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _url.dispose();
    _token.dispose();
    super.dispose();
  }

  void _save() {
    try {
      final existing = widget.connection;
      final token =
          _token.text.trim().isEmpty &&
              existing?.endpoint.toString() == _url.text.trim()
          ? existing!.token
          : _token.text;
      Navigator.pop(context, (
        value: CloudRegistrationConnection(_url.text, token),
      ));
    } on FormatException {
      setState(() => _error = 'Check URL and token');
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Registration Sync'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'HTTPS endpoint'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _token,
            obscureText: true,
            decoration: InputDecoration(
              labelText: widget.connection == null
                  ? 'Access token'
                  : 'Replace token',
              errorText: _error,
            ),
          ),
        ],
      ),
    ),
    actions: [
      if (widget.connection != null)
        TextButton(
          onPressed: () => Navigator.pop(context, (value: null)),
          child: const Text('Disconnect'),
        ),
      FilledButton(onPressed: _save, child: const Text('Save')),
    ],
  );
}
