import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/sync/cloud_registration_sync_service.dart';
import 'package:taptrack/ui/widgets/pin_prompt_dialog.dart';
import 'package:taptrack/ui/widgets/profile_avatar.dart';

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
    this.registrationsReceived = 0,
    this.onCheckRegistrations,
    this.onSyncChanged,
    this.profilePhoto,
    this.onProfilePhotoChanged,
    this.onRegisterId,
    this.onRequestProfessorAccess,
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
  final int registrationsReceived;
  final Future<void> Function()? onCheckRegistrations;
  final VoidCallback? onSyncChanged;
  final Uint8List? profilePhoto;
  final ValueChanged<Uint8List>? onProfilePhotoChanged;
  final VoidCallback? onRegisterId;
  final VoidCallback? onRequestProfessorAccess;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _pickingPhoto = false;
  bool _checkingRegistrations = false;
  bool get _usesDeviceRegistration =>
      widget.cloud?.usesDeviceRegistration ?? false;
  bool get _canRequestProfessorAccess =>
      _usesDeviceRegistration &&
      widget.professor != null &&
      widget.syncResult != RegistrationSyncResult.awaitingApproval &&
      widget.syncResult != RegistrationSyncResult.accessRevoked &&
      widget.syncResult != RegistrationSyncResult.synced;

  Future<void> _checkRegistrations() async {
    setState(() => _checkingRegistrations = true);
    try {
      await widget.onCheckRegistrations?.call();
    } finally {
      if (mounted) setState(() => _checkingRegistrations = false);
    }
  }

  Future<void> _pickPhoto() async {
    final accountId = widget.professor?.id ?? widget.student!.id;
    setState(() => _pickingPhoto = true);
    try {
      final file = await openFile();
      if (file == null || !mounted) return;
      final photo = await _decodePhoto(await file.readAsBytes());
      if (!mounted) return;
      await widget.repository.saveProfilePhoto(accountId, photo);
      if (mounted) widget.onProfilePhotoChanged?.call(photo);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn’t open that image. Choose another file.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _pickingPhoto = false);
    }
  }

  Future<Uint8List> _decodePhoto(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      getTargetSize: (width, height) => width >= height
          ? ui.TargetImageSize(width: width.clamp(1, 448))
          : ui.TargetImageSize(height: height.clamp(1, 448)),
    );
    ui.Image? image;
    try {
      image = (await codec.getNextFrame()).image;
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      if (png == null) throw const FormatException('Image encoding failed');
      return png.buffer.asUint8List(png.offsetInBytes, png.lengthInBytes);
    } finally {
      image?.dispose();
      codec.dispose();
    }
  }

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
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('PIN updated')));
      }
    }
  }

  Future<void> _deleteAccount(BuildContext context) async {
    final professor = widget.professor;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this account?'),
        content: Text(
          professor != null
              ? 'Your course folders, schedule and attendance sheets on this phone will be deleted. This can’t be undone.'
              : 'Your profile and saved schedule will be removed from this phone. Attendance already recorded by your professors is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    if (professor != null) {
      final saved = await widget.repository.findProfessorById(professor.id);
      if (saved == null || !context.mounted) return;
      final verified = await PinPromptDialog.verifyWithDialog(
        context,
        widget.pinLockService,
        title: 'Enter PIN to delete',
        verifyPin: (pin) async => PinHasher.verifyPin(pin, saved.pinHash),
      );
      if (!verified) return;
    }
    await widget.repository.deleteAccount(
      professor != null ? AppRole.professor : AppRole.student,
      professor?.id ?? widget.student!.id,
    );
    widget.onLogout();
  }

  Future<void> _syncSettings(BuildContext context) async {
    final id = widget.professor?.id ?? widget.student!.id;
    final cloud = widget.cloud!;
    final connection = await cloud.connection(id);
    if (!context.mounted) return;
    final edited = await showDialog<({CloudRegistrationConnection? value})>(
      context: context,
      builder: (_) => _SyncDialog(
        connection: connection,
        hostedEndpoint: cloud.hostedEndpoint,
      ),
    );
    if (edited == null) return;
    await cloud.configure(id, edited.value);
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
                ProfileAvatar(
                  name: widget.professor?.name ?? widget.student!.fullName,
                  photo: widget.profilePhoto,
                  size: 48,
                ),
                if (widget.onProfilePhotoChanged != null)
                  IconButton.filledTonal(
                    tooltip: 'Upload profile photo',
                    onPressed: _pickingPhoto ? null : _pickPhoto,
                    icon: const Icon(Icons.add_a_photo_rounded, size: 20),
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
          Row(
            children: [
              Icon(Icons.palette_rounded, size: 17, color: tt.textSecondary),
              const SizedBox(width: 8),
              Text('Appearance', style: Theme.of(context).textTheme.titleSmall),
            ],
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
                if (widget.onRegisterId != null)
                  ListTile(
                    leading: const Icon(Icons.badge_rounded),
                    title: Text(
                      widget.student?.nfcUid == null
                          ? 'Register ID'
                          : 'Edit Profile',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: widget.onRegisterId,
                  ),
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
                    title: Text(
                      _canRequestProfessorAccess
                          ? 'Request professor access'
                          : 'Registration Sync',
                    ),
                    subtitle: Text(switch (widget.syncResult) {
                      RegistrationSyncResult.synced =>
                        widget.registrationsReceived > 0
                            ? '${widget.registrationsReceived} updates received'
                            : 'Up to date',
                      RegistrationSyncResult.offline => 'Waiting for internet',
                      RegistrationSyncResult.awaitingApproval =>
                        'Waiting for this phone to be approved',
                      RegistrationSyncResult.accessRevoked =>
                        'Access was revoked',
                      RegistrationSyncResult.retryLater =>
                        'Sync will retry shortly',
                      RegistrationSyncResult.needsAttention =>
                        _usesDeviceRegistration
                            ? 'Check the connection or registration details'
                            : 'Check sync settings',
                      _ =>
                        _canRequestProfessorAccess
                            ? 'One-time approval for this phone'
                            : _usesDeviceRegistration
                            ? 'Register your school ID to sync'
                            : 'Set up sync',
                    }),
                    trailing:
                        !_usesDeviceRegistration || _canRequestProfessorAccess
                        ? const Icon(Icons.chevron_right_rounded)
                        : null,
                    onTap: _usesDeviceRegistration
                        ? (_canRequestProfessorAccess
                              ? widget.onRequestProfessorAccess
                              : null)
                        : () => _syncSettings(context),
                  ),
                if (widget.professor != null &&
                    widget.cloud != null &&
                    widget.onCheckRegistrations != null &&
                    !_canRequestProfessorAccess &&
                    widget.syncResult != RegistrationSyncResult.unconfigured &&
                    widget.syncResult != null)
                  ListTile(
                    leading: const Icon(Icons.sync_rounded),
                    title: Text(
                      _checkingRegistrations
                          ? 'Checking registrations…'
                          : 'Check for registrations',
                    ),
                    onTap: _checkingRegistrations ? null : _checkRegistrations,
                  ),
                ListTile(
                  leading: const Icon(Icons.logout_rounded),
                  title: const Text('Log Out'),
                  onTap: widget.onLogout,
                ),
                ListTile(
                  key: const Key('settings_delete_account'),
                  leading: Icon(
                    Icons.delete_outline_rounded,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: Text(
                    'Delete Account',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  onTap: () => _deleteAccount(context),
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
  const _SyncDialog({this.connection, this.hostedEndpoint});
  final CloudRegistrationConnection? connection;
  final Uri? hostedEndpoint;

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
      final endpoint = widget.hostedEndpoint?.toString() ?? _url.text.trim();
      final token =
          _token.text.trim().isEmpty &&
              existing?.endpoint.toString() == endpoint
          ? existing!.token
          : _token.text;
      Navigator.pop(context, (
        value: CloudRegistrationConnection(endpoint, token),
      ));
    } on FormatException {
      setState(
        () => _error = widget.hostedEndpoint == null
            ? 'Check URL and token'
            : 'Check the access token',
      );
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Registration Sync'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.hostedEndpoint == null) ...[
            TextField(
              controller: _url,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'HTTPS endpoint'),
            ),
            const SizedBox(height: 10),
          ],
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
