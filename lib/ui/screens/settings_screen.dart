import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/sync/cloud_registration_sync_service.dart';
import 'package:taptrack/ui/widgets/pin_prompt_dialog.dart';
import 'package:taptrack/ui/widgets/sliding_selector.dart';

class SettingsScreen extends StatelessWidget {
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

  Future<void> _changePin(BuildContext context) async {
    final saved = await repository.findProfessorById(professor!.id);
    if (saved == null || !context.mounted) return;
    final verified = await PinPromptDialog.verifyWithDialog(
      context,
      pinLockService,
      title: 'Current PIN',
      verifyPin: (pin) async => PinHasher.verifyPin(pin, saved.pinHash),
    );
    if (!verified || !context.mounted) return;
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => const _NewPinDialog(),
    );
    if (pin != null) {
      await repository.updateProfessorPin(saved.id, PinHasher.hashPin(pin));
    }
  }

  Future<void> _syncSettings(BuildContext context) async {
    final id = professor?.id ?? student!.id;
    final connection = await cloud!.connection(id);
    if (!context.mounted) return;
    final edited = await showDialog<({CloudRegistrationConnection? value})>(
      context: context,
      builder: (_) => _SyncDialog(connection: connection),
    );
    if (edited == null) return;
    await cloud!.configure(id, edited.value);
    onSyncChanged?.call();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 112),
      children: [
        Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 18),
        Material(
          color: context.tt.surfaceElevated,
          borderRadius: BorderRadius.circular(20),
          child: ListTile(
            leading: Icon(
              professor == null ? Icons.badge_outlined : Icons.school_outlined,
            ),
            title: Text(professor?.name ?? student!.fullName),
            subtitle: Text(professor == null ? 'Student' : 'Professor'),
          ),
        ),
        const SizedBox(height: 24),
        Text('Appearance', style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        SlidingSelector(
          labels: const ['System', 'Dark', 'Light'],
          index: const [
            ThemeMode.system,
            ThemeMode.dark,
            ThemeMode.light,
          ].indexOf(themeMode),
          onSelect: (index) => onThemeModeChanged(
            const [ThemeMode.system, ThemeMode.dark, ThemeMode.light][index],
          ),
        ),
        const SizedBox(height: 20),
        Material(
          color: context.tt.surfaceElevated,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              if (professor != null)
                ListTile(
                  leading: const Icon(Icons.pin_outlined),
                  title: const Text('Change PIN'),
                  onTap: () => _changePin(context),
                ),
              if (cloud != null)
                ListTile(
                  leading: const Icon(Icons.cloud_outlined),
                  title: const Text('Registration Sync'),
                  subtitle: Text(switch (syncResult) {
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
                onTap: onLogout,
              ),
            ],
          ),
        ),
      ],
    ),
  );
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
