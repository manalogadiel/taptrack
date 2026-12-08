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
import 'package:taptrack/ui/widgets/sliding_selector.dart';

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
  static const _themeModes = [ThemeMode.system, ThemeMode.dark, ThemeMode.light];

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
    }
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tileDivider = Divider(
      height: 1,
      thickness: 0.6,
      indent: 56,
      endIndent: 16,
      color: tt.hairline,
    );
    final tiles = <Widget>[
      if (widget.onRegisterId != null)
        ListTile(
          leading: const Icon(Icons.badge_rounded),
          title: Text(
            widget.student?.nfcUid == null ? 'Register ID' : 'Edit Profile',
          ),
          trailing: Icon(Icons.chevron_right_rounded, color: tt.textMuted),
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
          trailing: Icon(Icons.chevron_right_rounded, color: tt.textMuted),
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
          subtitle: Text(
            switch (widget.syncResult) {
              RegistrationSyncResult.synced =>
                widget.registrationsReceived > 0
                    ? '${widget.registrationsReceived} updates received'
                    : 'Up to date',
              RegistrationSyncResult.offline => 'Waiting for internet',
              RegistrationSyncResult.awaitingApproval =>
                'Waiting for this phone to be approved',
              RegistrationSyncResult.accessRevoked => 'Access was revoked',
              RegistrationSyncResult.retryLater => 'Sync will retry shortly',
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
            },
            style: TextStyle(color: tt.textSecondary, fontSize: 12),
          ),
          trailing: !_usesDeviceRegistration || _canRequestProfessorAccess
              ? Icon(Icons.chevron_right_rounded, color: tt.textMuted)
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
        leading: Icon(Icons.logout_rounded, color: tt.absent),
        title: Text(
          'Log Out',
          style: TextStyle(color: tt.absent, fontWeight: FontWeight.w600),
        ),
        onTap: widget.onLogout,
      ),
    ];

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 116),
        children: [
          Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: tt.surface,
              borderRadius: BorderRadius.circular(24),
              boxShadow: tt.cardShadow(isDark: isDark),
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ProfileAvatar(
                      name: widget.professor?.name ?? widget.student!.fullName,
                      photo: widget.profilePhoto,
                      size: 56,
                    ),
                    if (widget.onProfilePhotoChanged != null)
                      Positioned(
                        right: -5,
                        bottom: -5,
                        child: SizedBox(
                          width: 28,
                          height: 28,
                          child: IconButton(
                            tooltip: 'Upload profile photo',
                            padding: EdgeInsets.zero,
                            style: IconButton.styleFrom(
                              backgroundColor: tt.primaryActionBg,
                              foregroundColor: tt.primaryActionFg,
                              side: BorderSide(color: tt.surface, width: 2),
                            ),
                            onPressed: _pickingPhoto ? null : _pickPhoto,
                            icon: const Icon(
                              Icons.add_a_photo_rounded,
                              size: 13.5,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.professor?.name ?? widget.student!.fullName,
                        style: Theme.of(context).textTheme.titleLarge,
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
          const SizedBox(height: 24),
          Text('APPEARANCE', style: AppTheme.eyebrow(tt)),
          const SizedBox(height: 10),
          SlidingSelector(
            labels: const ['System', 'Dark', 'Light'],
            index: _themeModes.indexOf(widget.themeMode).clamp(0, 2),
            height: 38,
            onSelect: (index) => widget.onThemeModeChanged(_themeModes[index]),
          ),
          const SizedBox(height: 24),
          Text('SECURITY & MODE', style: AppTheme.eyebrow(tt)),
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
                  for (var i = 0; i < tiles.length; i++) ...[
                    if (i > 0) tileDivider,
                    tiles[i],
                  ],
                ],
              ),
            ),
          ),
        ],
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
