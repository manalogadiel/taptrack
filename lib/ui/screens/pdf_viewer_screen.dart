import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/pdf/attendance_pdf_service.dart';

class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({
    super.key,
    required this.repository,
    required this.course,
    required this.professor,
    required this.session,
  });

  final TapTrackRepository repository;
  final Course course;
  final Professor professor;
  final SessionRecord session;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  late Future<Uint8List> _pdf = _buildPdf();

  Future<Uint8List> _buildPdf() async {
    final logs = await widget.repository.listSessionLogs(widget.session.id);
    Uint8List? logo;
    try {
      final data = await rootBundle.load('assets/images/bsu_logo.jpg');
      logo = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } catch (_) {
      // The PDF service supplies a fallback mark.
    }
    return AttendancePdfService.buildAttendancePdfBytes(
      course: widget.course,
      professor: widget.professor,
      session: widget.session,
      logs: logs,
      logoBytes: logo,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('PDF Preview')),
    body: SafeArea(
      top: false,
      child: FutureBuilder<Uint8List>(
        future: _pdf,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final bytes = snapshot.data;
          if (bytes == null) {
            return Center(
              child: TextButton(
                onPressed: () => setState(() => _pdf = _buildPdf()),
                child: const Text('Retry PDF'),
              ),
            );
          }
          return PdfPreview(
            key: ObjectKey(bytes),
            build: (_) async => bytes,
            canChangePageFormat: false,
            canChangeOrientation: false,
            canDebug: false,
            pdfFileName: AttendancePdfService.fileName(
              widget.course,
              widget.session,
            ),
          );
        },
      ),
    ),
  );
}
