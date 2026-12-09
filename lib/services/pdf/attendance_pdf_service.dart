import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:taptrack/core/utils/date_labels.dart';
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
      ..sort(
        (a, b) =>
            _sheetName(a.student)
                .toLowerCase()
                .compareTo(_sheetName(b.student).toLowerCase()),
      );

    final dateLabel = longDate(session.startedAt);
    final timeRange =
        '${clockTime(session.startedAt)} - ${session.closedAt != null ? clockTime(session.closedAt!) : 'in progress'}';
    final generated = DateTime.now();
    final department = professor.department.trim();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Generated ${shortDate(generated)}, ${clockTime(generated)} with TapTrack',
                style: const pw.TextStyle(
                  fontSize: 7.5,
                  color: PdfColors.grey600,
                ),
              ),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(
                  fontSize: 7.5,
                  color: PdfColors.grey600,
                ),
              ),
            ],
          ),
        ),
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
                        department.isEmpty
                            ? 'ATTENDANCE SHEET'
                            : _latin('ATTENDANCE SHEET  |  $department'),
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
                      _latin('${course.code} - ${course.section}'),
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
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      _latin(course.title),
                      style: pw.TextStyle(
                        fontSize: 11,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      _latin(
                        'Instructor: ${professor.name}  |  Time: $timeRange',
                      ),
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Text(
                'Present $presentCount   Late $lateCount   Absent $absentCount   Total ${included.length}',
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
              columnWidths: const {
                0: pw.FixedColumnWidth(24),
                1: pw.FixedColumnWidth(64),
                2: pw.FlexColumnWidth(),
                3: pw.FixedColumnWidth(48),
                4: pw.FixedColumnWidth(58),
                5: pw.FixedColumnWidth(50),
              },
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
                  if (sortedLogs[i].log.status == AttendanceStatus.absent)
                    [
                      '${i + 1}',
                      sortedLogs[i].student.srCode,
                      _latin(_sheetName(sortedLogs[i].student)),
                      '-',
                      '-',
                      sortedLogs[i].log.status.label,
                    ]
                  else
                    [
                      '${i + 1}',
                      sortedLogs[i].student.srCode,
                      _latin(_sheetName(sortedLogs[i].student)),
                      sortedLogs[i].log.method.label,
                      clockTime(sortedLogs[i].log.tappedAt),
                      sortedLogs[i].log.status.label,
                    ],
              ],
            ),
          pw.SizedBox(height: 28),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              _signatureBlock('Instructor Signature', _latin(professor.name)),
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

    final filePath = p.join(reportsDir.path, fileName(course, session));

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

  /// `CS_3103_Sec_A_2026-12-08_0830.pdf`
  static String fileName(Course course, SessionRecord session) {
    String safe(String v) => v
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final t = session.startedAt;
    final hhmm =
        '${t.hour.toString().padLeft(2, '0')}${t.minute.toString().padLeft(2, '0')}';
    final section = safe(course.section);
    final stem = [
      safe(course.code),
      if (section.isNotEmpty) section,
      isoDate(t),
      hhmm,
    ].join('_');
    return '$stem.pdf';
  }

  /// The built-in PDF font is Latin-1 only; map common typography and drop
  /// anything else so a name like `D’Angelo` never breaks the export.
  static String _latin(String value) => String.fromCharCodes(
    value
        .replaceAll(RegExp('[‘’]'), "'")
        .replaceAll(RegExp('[“”]'), '"')
        .replaceAll(RegExp('[–—]'), '-')
        .runes
        .map((r) => r <= 0xFF ? r : 0x3F),
  );

  /// Sheet order and display: `Dela Cruz, Juan A.` when the name parts are
  /// known; otherwise the name as entered.
  static String _sheetName(Student student) {
    final parts = student.nameParts;
    if (parts == null || parts.last.isEmpty) return student.fullName;
    final given = [
      parts.first,
      parts.middleInitial,
    ].where((v) => v.isNotEmpty).join(' ');
    final suffix = parts.suffix.isEmpty ? '' : ' ${parts.suffix}';
    return '${parts.last}$suffix, $given';
  }
}
