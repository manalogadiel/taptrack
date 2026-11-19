import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/widgets/quick_register_sheet.dart';

Future<Student?> registerStudent(
  BuildContext context, {
  required TapTrackRepository repository,
  required NfcScannerService reader,
  Student? account,
  bool editProfile = false,
}) async {
  final expectedUid = editProfile ? account?.nfcUid : null;
  if (editProfile && expectedUid == null) return null;
  final data = await QuickRegisterSheet.open(
    context,
    reader: reader,
    student: account,
    expectedUid: expectedUid,
  );
  if (data == null || !context.mounted) return null;
  try {
    final student = await repository.registerSchoolId(
      srCode: data.srCode,
      fullName: data.fullName,
      nameParts: data.name,
      program: data.program,
      section: data.section,
      nfcUid: data.nfcUid,
      localAccountId: account?.id,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(editProfile ? 'Profile updated' : 'Card registered'),
        ),
      );
    }
    return student;
  } on StateError {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Card or SR code already linked')),
      );
    }
    return null;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Registration failed')));
    }
    return null;
  }
}
