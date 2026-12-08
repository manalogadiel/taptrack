import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/core/utils/pin_hasher.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/screens/create_account_screen.dart';
import 'package:taptrack/ui/widgets/pin_prompt_dialog.dart';
import 'package:taptrack/ui/widgets/profile_avatar.dart';
import 'package:taptrack/ui/widgets/register_student.dart';
import 'package:taptrack/ui/widgets/taptrack_brand_mark.dart';

/// Saved account selector screen displaying each profile's photo or
/// colored first-letter circle in a clean borderless 2-column grid.
class SelectAccountScreen extends StatefulWidget {
  const SelectAccountScreen({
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
  State<SelectAccountScreen> createState() => _SelectAccountScreenState();
}

class _SavedAccountEntry {
  const _SavedAccountEntry({
    required this.id,
    required this.role,
    required this.name,
    required this.roleLabel,
    this.photo,
    this.professor,
    this.student,
  });

  final String id;
  final AppRole role;
  final String name;
  final String roleLabel;
  final Uint8List? photo;
  final Professor? professor;
  final Student? student;
}

class _SelectAccountScreenState extends State<SelectAccountScreen> {
  late Future<List<_SavedAccountEntry>> _accountsFuture = _loadAccounts();
  bool _opening = false;
  String? _error;

  Future<List<_SavedAccountEntry>> _loadAccounts() async {
    final professors = await widget.repository.listProfessors();
    final students = await widget.repository.listStudents(
      localAccountsOnly: true,
    );
    final entries = <_SavedAccountEntry>[];

    for (final professor in professors) {
      final photo = await widget.repository.profilePhoto(professor.id);
      entries.add(
        _SavedAccountEntry(
          id: professor.id,
          role: AppRole.professor,
          name: professor.name,
          roleLabel: 'Professor',
          photo: photo,
          professor: professor,
        ),
      );
    }

    for (final student in students) {
      final photo = await widget.repository.profilePhoto(student.id);
      entries.add(
        _SavedAccountEntry(
          id: student.id,
          role: AppRole.student,
          name: student.fullName,
          roleLabel: 'Student',
          photo: photo,
          student: student,
        ),
      );
    }

    return entries;
  }

  void _reloadAccounts() {
    setState(() {
      _accountsFuture = _loadAccounts();
      _error = null;
    });
  }

  Future<void> _openEntry(_SavedAccountEntry entry) async {
    if (_opening) return;
    if (entry.student != null &&
        entry.student!.nfcUid != null &&
        widget.nfcService != null) {
      await _signInStudent();
      return;
    }

    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      if (entry.professor != null) {
        final allowed = await PinPromptDialog.verifyWithDialog(
          context,
          widget.pinLockService,
          verifyPin: (pin) async =>
              PinHasher.verifyPin(pin, entry.professor!.pinHash),
        );
        if (!allowed || !mounted) return;
      }
      await widget.pinLockService.activateProfile(entry.role, entry.id);
      if (mounted) widget.onCompleted(entry.role, entry.id);
    } catch (_) {
      if (mounted) setState(() => _error = 'Account unavailable');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _signInStudent() async {
    final reader = widget.nfcService;
    if (_opening || reader == null) return;
    setState(() {
      _opening = true;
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
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _openCreateAccount() async {
    if (_opening) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (routeContext) => CreateAccountScreen(
          repository: widget.repository,
          pinLockService: widget.pinLockService,
          nfcService: widget.nfcService,
          showBackButton: true,
          onCompleted: (role, profileId) {
            Navigator.of(routeContext).pop();
            widget.onCompleted(role, profileId);
          },
        ),
      ),
    );
    if (mounted) _reloadAccounts();
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return FutureBuilder<List<_SavedAccountEntry>>(
      future: _accountsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final accounts = snapshot.data ?? const <_SavedAccountEntry>[];

        if (accounts.isEmpty && !snapshot.hasError) {
          return CreateAccountScreen(
            repository: widget.repository,
            pinLockService: widget.pinLockService,
            nfcService: widget.nfcService,
            onCompleted: widget.onCompleted,
          );
        }

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 28, 20, 20),
                    child: Column(
                      children: [
                        const TapTrackBrandMark(size: 52),
                        const SizedBox(height: 16),
                        Text(
                          'Select Account',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 28),

                        if (snapshot.hasError)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Text(
                              'Accounts unavailable',
                              style: TextStyle(color: tt.absent),
                            ),
                          ),

                        LayoutBuilder(
                          builder: (context, constraints) {
                            final tileWidth = (constraints.maxWidth - 14) / 2;
                            return Wrap(
                              spacing: 14,
                              runSpacing: 14,
                              children: [
                                for (final entry in accounts)
                                  SizedBox(
                                    width: tileWidth,
                                    child: _AccountAvatarCard(
                                      entry: entry,
                                      disabled: _opening,
                                      onTap: () => _openEntry(entry),
                                    ),
                                  ),
                                SizedBox(
                                  width: tileWidth,
                                  child: _AddAccountTile(
                                    disabled: _opening,
                                    onTap: _openCreateAccount,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),

                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            _error!,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: tt.absent, fontSize: 13),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                if (widget.nfcService != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                    child: SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: FilledButton.tonalIcon(
                        key: const Key('select_account_nfc_signin_btn'),
                        onPressed: _opening ? null : _signInStudent,
                        style: FilledButton.styleFrom(
                          backgroundColor: tt.surfaceElevated,
                          foregroundColor: tt.textPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        icon: const Icon(
                          Icons.contactless_rounded,
                          color: TapTrackColors.nfcBlue,
                          size: 20,
                        ),
                        label: const Text(
                          'Tap School ID to Sign In',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AccountAvatarCard extends StatelessWidget {
  const _AccountAvatarCard({
    required this.entry,
    required this.disabled,
    required this.onTap,
  });

  final _SavedAccountEntry entry;
  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: isDark ? tt.surfaceElevated : tt.surface,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: disabled ? null : onTap,
        child: SizedBox(
          height: 160,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ProfileAvatar(
                  name: entry.name,
                  photo: entry.photo,
                  size: 68,
                  seedKey: entry.id,
                ),
                const SizedBox(height: 12),
                Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: tt.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.roleLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: tt.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddAccountTile extends StatelessWidget {
  const _AddAccountTile({required this.disabled, required this.onTap});

  final bool disabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: isDark ? tt.surface : tt.surfaceElevated,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        key: const Key('add_account_tile'),
        borderRadius: BorderRadius.circular(24),
        onTap: disabled ? null : onTap,
        child: SizedBox(
          height: 160,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? tt.surfaceElevated : tt.surface,
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    size: 26,
                    color: tt.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Add Account',
                  style: TextStyle(
                    color: tt.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
