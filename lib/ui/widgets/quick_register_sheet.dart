import 'dart:async';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/widgets/nfc_tap_guide.dart';
import 'package:taptrack/ui/widgets/pvc_id_card_3d.dart';
import 'package:taptrack/ui/widgets/student_registration_fields.dart';

class QuickRegisterData {
  const QuickRegisterData({
    required this.srCode,
    required this.name,
    required this.program,
    required this.section,
    required this.nfcUid,
  });
  final String srCode;
  final StudentName name;
  String get fullName => name.fullName;
  final String program;
  final String section;
  final String nfcUid;
}

class QuickRegisterSheet extends StatefulWidget {
  const QuickRegisterSheet({
    super.key,
    this.nfcUid,
    this.reader,
    this.student,
    this.fullScreen = false,
    this.expectedUid,
    this.onSchoolIdSignIn,
  });

  final String? nfcUid;
  final NfcScannerService? reader;
  final Student? student;
  final bool fullScreen;
  final String? expectedUid;
  final Future<Student?> Function(String srCode, String nfcUid)?
  onSchoolIdSignIn;

  static Future<Student?> openSignIn(
    BuildContext context, {
    required NfcScannerService reader,
    required Future<Student?> Function(String srCode, String nfcUid) signIn,
  }) => Navigator.of(context).push<Student>(
    MaterialPageRoute(
      builder: (_) => QuickRegisterSheet(
        reader: reader,
        fullScreen: true,
        onSchoolIdSignIn: signIn,
      ),
    ),
  );

  static Future<QuickRegisterData?> open(
    BuildContext context, {
    required NfcScannerService reader,
    Student? student,
    String? expectedUid,
  }) => Navigator.of(context).push<QuickRegisterData>(
    MaterialPageRoute(
      builder: (_) => QuickRegisterSheet(
        reader: reader,
        student: student,
        expectedUid: expectedUid,
        fullScreen: true,
      ),
    ),
  );

  static Future<QuickRegisterData?> show(
    BuildContext context, {
    String? nfcUid,
    NfcScannerService? reader,
    Student? student,
  }) => showModalBottomSheet<QuickRegisterData>(
    context: context,
    isScrollControlled: true,
    builder: (_) =>
        QuickRegisterSheet(nfcUid: nfcUid, reader: reader, student: student),
  );

  @override
  State<QuickRegisterSheet> createState() => _QuickRegisterSheetState();
}

class _QuickRegisterSheetState extends State<QuickRegisterSheet>
    with WidgetsBindingObserver {
  late final _input = StudentRegistrationInput(
    _editing ? widget.student : null,
  );
  late String? _uid = widget.nfcUid;
  final _detailsHeading = GlobalKey();
  String _readerLabel = 'Checking NFC';
  bool _waitingForTap = false;
  bool _checking = false;
  bool get _editing => widget.expectedUid != null;
  bool get _signingIn => widget.onSchoolIdSignIn != null;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.reader != null) unawaited(_listen());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _uid == null) {
      unawaited(_listen());
    }
  }

  Future<void> _listen() async {
    final reader = widget.reader;
    if (reader == null || _checking) return;
    setState(() => _checking = true);
    try {
      await reader.stopListening();
      final state = await reader.hardwareState();
      if (!mounted) return;
      setState(() {
        _waitingForTap = state == NfcHardwareState.enabled;
        _readerLabel = switch (state) {
          NfcHardwareState.enabled =>
            _editing ? 'Tap your linked school ID' : 'Waiting for ID tap…',
          NfcHardwareState.disabled => 'NFC is off',
          NfcHardwareState.unsupported => 'NFC unavailable',
        };
      });
      if (state == NfcHardwareState.enabled) {
        await reader.startListening((uid) {
          if (!mounted || _uid != null) return;
          if (_editing &&
              uid.trim().toUpperCase() !=
                  widget.expectedUid!.trim().toUpperCase()) {
            setState(() => _readerLabel = 'Use your linked school ID');
            return;
          }
          setState(() => _uid = uid);
          unawaited(reader.stopListening());
          if (widget.fullScreen) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final heading = _detailsHeading.currentContext;
              if (heading == null) return;
              unawaited(
                Scrollable.ensureVisible(
                  heading,
                  alignmentPolicy:
                      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
                  duration: MediaQuery.disableAnimationsOf(heading)
                      ? Duration.zero
                      : const Duration(milliseconds: 240),
                ),
              );
            });
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _waitingForTap = false;
          _readerLabel = 'Reader unavailable';
        });
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_uid == null) unawaited(widget.reader?.stopListening());
    _input.dispose();
    super.dispose();
  }

  void _submit() {
    final program = _editing || widget.student == null
        ? _input.program.text.trim()
        : widget.student!.program;
    final error = _input.validate(program);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(
      QuickRegisterData(
        srCode: _input.sr.text.trim(),
        name: _input.name,
        program: program,
        section: _input.section,
        nfcUid: _uid!,
      ),
    );
  }

  Future<void> _submitSignIn() async {
    final sr = _input.sr.text.trim();
    final uid = _uid;
    if (_submitting || uid == null) return;
    if (sr.isEmpty) {
      setState(() => _error = 'Enter your SR code.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final student = await widget.onSchoolIdSignIn!(sr, uid);
      if (!mounted) return;
      if (student == null) {
        setState(
          () => _error =
              'No profile on this phone matches this card and SR code.',
        );
        return;
      }
      Navigator.of(context).pop(student);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not open your profile. Try again.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  List<Widget> _signInFields(BuildContext context) => [
    Text('SR code', style: Theme.of(context).textTheme.labelLarge),
    const SizedBox(height: 6),
    Semantics(
      label: 'SR code',
      child: TextField(
        key: const Key('school_id_sign_in_sr'),
        controller: _input.sr,
        maxLength: 40,
        textInputAction: TextInputAction.go,
        onSubmitted: (_) => _submitSignIn(),
        decoration: const InputDecoration(
          hintText: '24-00001',
          counterText: '',
        ),
      ),
    ),
    if (_error != null) ...[
      const SizedBox(height: 8),
      Text(
        _error!,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ],
    const SizedBox(height: 16),
    FilledButton(
      onPressed: _submitting ? null : _submitSignIn,
      child: const Text('Sign in'),
    ),
  ];

  @override
  Widget build(BuildContext context) => widget.fullScreen
      ? _buildRegistrationPage(context)
      : _buildSheet(context);

  Widget _buildRegistrationPage(BuildContext context) {
    final theme = Theme.of(context);
    final tt = context.tt;
    final glow = _uid == null
        ? ScannerGlowState.waiting
        : ScannerGlowState.scanned;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 20, 0),
              child: Row(
                children: [
                  const BackButton(),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _signingIn
                          ? 'Sign in with school ID'
                          : _editing
                          ? 'Edit Profile'
                          : 'Register ID',
                      style: theme.textTheme.headlineSmall,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_uid == null) ...[
                      const Center(child: NfcTapGuide()),
                      const SizedBox(height: 12),
                    ],
                    Center(
                      child: Semantics(
                        liveRegion: true,
                        child: Text.rich(
                          TextSpan(
                            children: [
                              WidgetSpan(
                                alignment: PlaceholderAlignment.middle,
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 8,
                                  ),
                                  child: Icon(
                                    _uid == null
                                        ? Icons.contactless_rounded
                                        : Icons.check_rounded,
                                    color: glow.color,
                                    size: 22,
                                  ),
                                ),
                              ),
                              TextSpan(
                                text: _uid == null
                                    ? _readerLabel
                                    : 'Card detected',
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ),
                    if (_uid == null) ...[
                      const SizedBox(height: 6),
                      Center(child: PvcIdCard3D(glowState: glow)),
                      Text(
                        'Hold the school ID against the back of your phone.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: tt.textSecondary,
                        ),
                      ),
                      if (!_checking && !_waitingForTap)
                        Center(
                          child: TextButton(
                            onPressed: _listen,
                            child: const Text('Check NFC'),
                          ),
                        ),
                    ] else ...[
                      const SizedBox(height: 20),
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                _signingIn
                                    ? 'Confirm your SR code'
                                    : 'Student details',
                                key: _detailsHeading,
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: 12),
                              ...(_signingIn
                                  ? _signInFields(context)
                                  : _registrationFields(context)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSheet(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Register School ID',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              _uid == null ? Icons.nfc_rounded : Icons.check_circle_outline,
            ),
            title: Text(_uid == null ? _readerLabel : 'Card detected'),
            trailing: _uid == null
                ? TextButton(
                    onPressed: _checking ? null : _listen,
                    child: const Text('Recheck'),
                  )
                : null,
          ),
          ..._registrationFields(context),
        ],
      ),
    ),
  );

  List<Widget> _registrationFields(BuildContext context) => [
    StudentRegistrationFields(
      input: _input,
      keyPrefix: 'quick_reg',
      showProgram: _editing || widget.student == null,
    ),
    if (_error != null)
      Text(
        _error!,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    const SizedBox(height: 10),
    FilledButton(
      key: const Key('quick_reg_submit_btn'),
      onPressed: _uid == null ? null : _submit,
      child: Text(_editing ? 'Save Changes' : 'Register'),
    ),
  ];
}
