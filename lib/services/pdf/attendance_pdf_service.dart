import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:taptrack/data/models/models.dart';

/// Builds and persists official A4 attendance summary PDFs for closed sessions.
class AttendancePdfService {
  static Future<Uint8List> buildAttendancePdfBytes({
    required Course course,
    required Professor professor,
    required SessionRecord session,
    required List<SessionLogView> logs,
    Uint8List? logoBytes,
    Set<AttendanceStatus>? statuses,
  }) async {
    final doc = pw.Document();
    final included = statuses == null
        ? logs
        : logs.where((entry) => statuses.contains(entry.log.status)).toList();

    final presentCount = included
        .where((e) => e.log.status == AttendanceStatus.present)
        .length;
    final lateCount = included
        .where((e) => e.log.status == AttendanceStatus.late)
        .length;
    final absentCount = included
        .where((e) => e.log.status == AttendanceStatus.absent)
        .length;

    final sortedLogs = [...included]
      ..sort((a, b) => a.student.fullName.compareTo(b.student.fullName));

    final dateLabel = _formatDate(session.startedAt);
    final timeRange =
        '${_formatClock(session.startedAt)} - ${session.closedAt != null ? _formatClock(session.closedAt!) : "Active"}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          pw.Container(
            padding: const pw.EdgeInsets.only(bottom: 12),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: PdfColors.grey400, width: 0.8),
              ),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (logoBytes != null)
                  pw.Container(
                    width: 44,
                    height: 44,
                    margin: const pw.EdgeInsets.only(right: 12),
                    child: pw.Image(pw.MemoryImage(logoBytes)),
                  )
                else
                  pw.Container(
                    width: 44,
                    height: 44,
                    margin: const pw.EdgeInsets.only(right: 12),
                    alignment: pw.Alignment.center,
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#B91C1C'),
                      borderRadius: pw.BorderRadius.circular(22),
                    ),
                    child: pw.Text(
                      'BSU',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontWeight: pw.FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'BATANGAS STATE UNIVERSITY',
                        style: pw.TextStyle(
                          fontSize: 13,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'ATTENDANCE SHEET | ${professor.department}',
                        style: const pw.TextStyle(
                          fontSize: 9,
                          color: PdfColors.grey700,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      '${course.code} - ${course.section}',
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      dateLabel,
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    course.title,
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'Instructor: ${professor.name}  |  Window: $timeRange',
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: PdfColors.grey700,
                    ),
                  ),
                ],
              ),
              pw.Text(
                'Present: $presentCount   Late: $lateCount   Absent: $absentCount',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          if (sortedLogs.isEmpty)
            pw.Container(
              padding: const pw.EdgeInsets.all(20),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Text(
                'No attendance records were logged for this session.',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
            )
          else
            pw.TableHelper.fromTextArray(
              headerDecoration: pw.BoxDecoration(
                color: PdfColor.fromHex('#0F172A'),
              ),
              headerStyle: pw.TextStyle(
                color: PdfColors.white,
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              headers: const [
                '#',
                'SR Code',
                'Student Name',
                'Method',
                'Time In',
                'Status',
              ],
              data: [
                for (var i = 0; i < sortedLogs.length; i++)
                  [
                    '${i + 1}',
                    sortedLogs[i].student.srCode,
                    sortedLogs[i].student.fullName,
                    sortedLogs[i].log.method.label,
                    _formatClock(sortedLogs[i].log.tappedAt),
                    sortedLogs[i].log.status.label,
                  ],
              ],
            ),
          pw.SizedBox(height: 28),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _signatureBlock('Instructor Signature', professor.name),
              _signatureBlock('Noted By', 'Department Chairperson'),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<String> saveSessionPdf({
    required Course course,
    required Professor professor,
    required SessionRecord session,
    required List<SessionLogView> logs,
    Uint8List? logoBytes,
    Directory? outputDir,
  }) async {
    final baseDir = outputDir ?? await getApplicationDocumentsDirectory();
    final reportsDir = Directory(p.join(baseDir.path, 'reports'));
    await reportsDir.create(recursive: true);

    final safeCode = course.code.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_');
    final safeDate = _formatDate(session.startedAt);
    final shortId = session.id.length >= 6
        ? session.id.substring(0, 6)
        : session.id;
    final filePath = p.join(
      reportsDir.path,
      '${safeCode}_${safeDate}_$shortId.pdf',
    );

    final bytes = await buildAttendancePdfBytes(
      course: course,
      professor: professor,
      session: session,
      logs: logs,
      logoBytes: logoBytes,
    );
    await File(filePath).writeAsBytes(bytes, flush: true);
    return filePath;
  }

  static pw.Widget _signatureBlock(String caption, String name) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Container(width: 180, height: 0.8, color: PdfColors.grey600),
        pw.SizedBox(height: 4),
        pw.Text(
          name,
          style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
        ),
        pw.Text(
          caption,
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ],
    );
  }

  static String _formatDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  static String _formatClock(DateTime dt) {
    final h = dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    final suffix = dt.hour >= 12 ? 'PM' : 'AM';
    return '$h:$m $suffix';
  }
}
