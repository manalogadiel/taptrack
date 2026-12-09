import 'package:flutter/material.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/widgets/quick_register_sheet.dart';

Future<Student?> openSchoolIdSignIn(
  BuildContext context, {
  required TapTrackRepository repository,
  required NfcScannerService reader,
}) => QuickRegisterSheet.openSignIn(
  context,
  reader: reader,
  signIn: (sr, uid) => repository.signInWithSchoolId(srCode: sr, nfcUid: uid),
);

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
  } on StateError catch (error) {
    if (account != null && !editProfile && context.mounted) {
      final existing = await repository.findStudentByUid(data.nfcUid);
      if (context.mounted &&
          existing?.id != account.id &&
          existing?.nfcUid != null &&
          existing?.srCode ==
              TapTrackRepository.normalizeSrCode(data.srCode)) {
        final open = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Open your saved profile?'),
            content: const Text(
              'This school ID and SR code already match a profile on this phone.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Sign in'),
              ),
            ],
          ),
        );
        if (open != true || !context.mounted) return null;
        final signedIn = await repository.signInWithSchoolId(
          srCode: data.srCode,
          nfcUid: data.nfcUid,
        );
        if (signedIn != null) return signedIn;
      }
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
    return null;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
            const SnackBar(content: Text('Registration failed. Try again.')),
          );
    }
    return null;
  }
}
