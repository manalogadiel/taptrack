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
    required this.professor,
    required this.course,
    required this.session,
  });

  final TapTrackRepository repository;
  final Professor professor;
  final Course course;
  final SessionRecord session;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  final _selected = <AttendanceStatus>{};
  late Future<Uint8List> _pdf = _buildPdf();

  Future<Uint8List> _buildPdf() async {
    final selected = Set<AttendanceStatus>.of(_selected);
    final logs = await widget.repository.listSessionLogs(widget.session.id);
    final logo = await rootBundle.load('assets/images/bsu_logo.jpg');
    return AttendancePdfService.buildAttendancePdfBytes(
      course: widget.course,
      professor: widget.professor,
      session: widget.session,
      logs: logs,
      logoBytes: logo.buffer.asUint8List(
        logo.offsetInBytes,
        logo.lengthInBytes,
      ),
      statuses: selected.isEmpty ? null : selected,
    );
  }

  void _change(AttendanceStatus? status, bool selected) => setState(() {
    if (status == null) {
      _selected.clear();
    } else if (selected) {
      _selected.add(status);
    } else {
      _selected.remove(status);
    }
    _pdf = _buildPdf();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Attendance PDF')),
    body: SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                FilterChip(
                  label: const Text('All'),
                  selected: _selected.isEmpty,
                  onSelected: (_) => _change(null, true),
                ),
                for (final status in AttendanceStatus.values)
                  FilterChip(
                    label: Text(switch (status) {
                      AttendanceStatus.present => 'Present',
                      AttendanceStatus.late => 'Late',
                      AttendanceStatus.absent => 'Absent',
                    }),
                    selected: _selected.contains(status),
                    onSelected: (selected) => _change(status, selected),
                  ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder(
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
                  pdfFileName: 'taptrack-${widget.session.id}.pdf',
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}
