import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/widgets/quick_register_sheet.dart';

Future<Student?> registerStudent(
  BuildContext context, {
  required TapTrackRepository repository,
  required NfcScannerService reader,
  Course? course,
  Student? account,
}) async {
  final data = await QuickRegisterSheet.show(
    context,
    reader: reader,
    student: account,
    section: course?.section,
  );
  if (data == null || !context.mounted) return null;
  try {
    final student = await repository.registerSchoolId(
      srCode: data.srCode,
      fullName: data.fullName,
      program: data.program,
      section: data.section,
      nfcUid: data.nfcUid,
      courseId: course?.id,
      localAccountId: account?.id,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Card registered')));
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
