import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';

/// Modal dialog that verifies the 4-digit professor PIN locally.
class PinPromptDialog extends StatefulWidget {
  const PinPromptDialog({
    super.key,
    required this.pinLockService,
    this.title = 'Enter Professor PIN',
    this.subtitle = 'Confirm your 4-digit local PIN to continue.',
  });

  final PinLockService pinLockService;
  final String title;
  final String subtitle;

  static Future<bool> verifyWithDialog(
    BuildContext context,
    PinLockService pinLockService, {
    String title = 'Enter Professor PIN',
    String subtitle = 'Confirm your 4-digit local PIN to continue.',
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => PinPromptDialog(
        pinLockService: pinLockService,
        title: title,
        subtitle: subtitle,
      ),
    );
    return result ?? false;
  }

  @override
  State<PinPromptDialog> createState() => _PinPromptDialogState();
}

class _PinPromptDialogState extends State<PinPromptDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _checking = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_checking) return;
    final pin = _controller.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _error = 'Enter 4 digits');
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    final ok = await widget.pinLockService.verifyPin(pin);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _checking = false;
        _error = 'Incorrect 4-digit PIN';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return AlertDialog(
      backgroundColor: tt.surface,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.subtitle,
            style: TextStyle(color: tt.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('pin_prompt_input'),
            controller: _controller,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 4,
            decoration: InputDecoration(
              hintText: '4-digit PIN',
              counterText: '',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text('Cancel', style: TextStyle(color: tt.textSecondary)),
        ),
        FilledButton(
          key: const Key('pin_prompt_submit'),
          onPressed: _checking ? null : _submit,
          child: const Text('Unlock'),
        ),
      ],
    );
  }
}
