import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';

class QuickRegisterData {
  const QuickRegisterData({
    required this.srCode,
    required this.fullName,
    required this.program,
  });

  final String srCode;
  final String fullName;
  final String program;
}

/// Bottom sheet modal for Day-1 NFC student registration or cross-course enrollment.
class QuickRegisterSheet extends StatefulWidget {
  const QuickRegisterSheet({
    super.key,
    required this.nfcUid,
    this.courseLabel,
  });

  final String nfcUid;
  final String? courseLabel;

  static Future<QuickRegisterData?> show(
    BuildContext context, {
    required String nfcUid,
    String? courseLabel,
  }) {
    return showModalBottomSheet<QuickRegisterData>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          QuickRegisterSheet(nfcUid: nfcUid, courseLabel: courseLabel),
    );
  }

  @override
  State<QuickRegisterSheet> createState() => _QuickRegisterSheetState();
}

class _QuickRegisterSheetState extends State<QuickRegisterSheet> {
  final _srCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _progCtrl = TextEditingController(text: 'BS Computer Science');
  String? _error;

  @override
  void dispose() {
    _srCtrl.dispose();
    _nameCtrl.dispose();
    _progCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final sr = _srCtrl.text.trim();
    final name = _nameCtrl.text.trim();
    final prog = _progCtrl.text.trim();
    if (sr.isEmpty || name.isEmpty || prog.isEmpty) {
      setState(() => _error = 'Fill in SR code, student name, and program.');
      return;
    }
    Navigator.of(context).pop(
      QuickRegisterData(srCode: sr, fullName: name, program: prog),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Register School ID',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: tt.surfaceHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    widget.nfcUid,
                    style: TextStyle(
                      color: tt.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            if (widget.courseLabel != null) ...[
              const SizedBox(height: 4),
              Text(
                'Links this card and checks student into ${widget.courseLabel}.',
                style: TextStyle(color: tt.textSecondary, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              key: const Key('quick_reg_sr_field'),
              controller: _srCtrl,
              decoration: const InputDecoration(hintText: 'SR Code (e.g. 24-10001)'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('quick_reg_name_field'),
              controller: _nameCtrl,
              decoration: const InputDecoration(hintText: 'Student Full Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('quick_reg_prog_field'),
              controller: _progCtrl,
              decoration: const InputDecoration(hintText: 'Program'),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: TextStyle(color: tt.absent, fontSize: 12.5)),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                key: const Key('quick_reg_submit_btn'),
                onPressed: _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: tt.primaryActionBg,
                  foregroundColor: tt.primaryActionFg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Register & Check In'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
