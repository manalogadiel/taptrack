import 'dart:async';

import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';

class QuickRegisterData {
  const QuickRegisterData({
    required this.srCode,
    required this.fullName,
    required this.program,
    required this.section,
    required this.nfcUid,
  });
  final String srCode;
  final String fullName;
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
    this.section,
  });

  final String? nfcUid;
  final NfcScannerService? reader;
  final Student? student;
  final String? section;

  static Future<QuickRegisterData?> show(
    BuildContext context, {
    String? nfcUid,
    NfcScannerService? reader,
    Student? student,
    String? section,
  }) => showModalBottomSheet<QuickRegisterData>(
    context: context,
    isScrollControlled: true,
    builder: (_) => QuickRegisterSheet(
      nfcUid: nfcUid,
      reader: reader,
      student: student,
      section: section,
    ),
  );

  @override
  State<QuickRegisterSheet> createState() => _QuickRegisterSheetState();
}

class _QuickRegisterSheetState extends State<QuickRegisterSheet>
    with WidgetsBindingObserver {
  late final _sr = TextEditingController(text: widget.student?.srCode);
  late final _name = TextEditingController(text: widget.student?.fullName);
  late final _program = TextEditingController(text: widget.student?.program);
  late final _section = TextEditingController(
    text: widget.student?.section ?? widget.section,
  );
  late String? _uid = widget.nfcUid;
  String _readerLabel = 'Checking NFC';
  bool _checking = false;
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
      setState(
        () => _readerLabel = switch (state) {
          NfcHardwareState.enabled => 'Tap school ID',
          NfcHardwareState.disabled => 'NFC is off',
          NfcHardwareState.unsupported => 'NFC unavailable',
        },
      );
      if (state == NfcHardwareState.enabled) {
        await reader.startListening((uid) {
          if (!mounted || _uid != null) return;
          setState(() => _uid = uid);
          unawaited(reader.stopListening());
        });
      }
    } catch (_) {
      if (mounted) setState(() => _readerLabel = 'Reader unavailable');
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(widget.reader?.stopListening());
    _sr.dispose();
    _name.dispose();
    _program.dispose();
    _section.dispose();
    super.dispose();
  }

  void _submit() {
    final fields = [
      _sr,
      _name,
      _program,
      _section,
    ].map((field) => field.text.trim()).toList();
    if (fields.any((value) => value.isEmpty)) {
      setState(() => _error = 'Complete all fields');
      return;
    }
    Navigator.of(context).pop(
      QuickRegisterData(
        srCode: fields[0],
        fullName: fields[1],
        program: fields[2],
        section: fields[3],
        nfcUid: _uid!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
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
          _field('sr', 'SR Code', _sr, readOnly: widget.student != null),
          _field('name', 'Full Name', _name),
          _field('prog', 'Program', _program),
          _field('section', 'Section', _section),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 10),
          FilledButton(
            key: const Key('quick_reg_submit_btn'),
            onPressed: _uid == null ? null : _submit,
            child: const Text('Register'),
          ),
        ],
      ),
    ),
  );

  Widget _field(
    String key,
    String label,
    TextEditingController ctrl, {
    bool readOnly = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      key: Key('quick_reg_${key}_field'),
      controller: ctrl,
      readOnly: readOnly,
      maxLength: 100,
      textCapitalization: TextCapitalization.words,
      decoration: InputDecoration(labelText: label, counterText: ''),
    ),
  );
}
