import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/services/pdf/attendance_pdf_service.dart';
import 'package:taptrack/services/schedule/schediel_import_parser.dart';

void main() {
  group('SchedielImportParser', () {
    test(
      'parses raw JSON arrays and objects with flexible day/time formats',
      () {
        const jsonInput = '''
      {
        "classes": [
          {
            "courseCode": "CS 3103",
            "section": "Sec A",
            "title": "Operating Systems",
            "day": "Wed",
            "startTime": "08:30",
            "endTime": "10:00",
            "room": "Lab 304"
          },
          {
            "code": "IT 2201",
            "section": "Sec B",
            "name": "Networking",
            "dayOfWeek": 5,
            "start": "13:30",
            "end": "15:00",
            "room": "Rm 202"
          },
          {
            "title": "Missing code should be skipped"
          }
        ]
      }
      ''';

        final result = SchedielImportParser.parse(jsonInput);
        expect(result.items.length, 2);
        expect(result.skippedCount, 1);

        expect(result.items[0].courseCode, 'CS 3103');
        expect(result.items[0].dayOfWeek, DateTime.wednesday);
        expect(result.items[0].room, 'Lab 304');

        expect(result.items[1].courseCode, 'IT 2201');
        expect(result.items[1].dayOfWeek, DateTime.friday);
        expect(result.items[1].courseTitle, 'Networking');
      },
    );

    test('decodes a current Schediel recurring week share offline', () {
      final payload = jsonEncode({
        'schemaVersion': '1.0',
        'items': [
          {
            'title': 'CS 3103',
            'time': {
              'kind': 'timed',
              'startTime': '08:00',
              'endTime': '09:30',
              'startDate': '2026-11-16',
              'timeZone': 'Asia/Manila',
              'endDayOffset': 0,
            },
            'recurrence': {
              'frequency': 'weekly',
              'interval': 1,
              'weekdays': [1, 3],
            },
            'details': {'location': 'Lab 304'},
          },
        ],
      });
      final packed = base64Url
          .encode(gzip.encode(utf8.encode(payload)))
          .replaceAll('=', '');
      final result = SchedielImportParser.parse(
        'Schedule: schediel://import?v=1#$packed',
      );
      expect(result.skippedCount, 0);
      expect(result.items.map((item) => item.dayOfWeek), [1, 3]);
      expect(result.items.first.room, 'Lab 304');
    });

    test('parses schediel:// base64url share links cleanly', () {
      final jsonPayload = jsonEncode([
        {
          'courseCode': 'CS 3201',
          'section': 'Sec C',
          'title': 'Software Engineering',
          'day': 'Monday',
          'startTime': '10:30',
          'endTime': '12:00',
          'room': 'Lab 301',
        },
      ]);
      final encoded = base64Url.encode(utf8.encode(jsonPayload));
      final link = 'schediel://import?data=$encoded';

      final result = SchedielImportParser.parse(link);
      expect(result.items.length, 1);
      expect(result.skippedCount, 0);
      expect(result.items.first.courseCode, 'CS 3201');
      expect(result.items.first.dayOfWeek, DateTime.monday);
    });
  });

  group('AttendancePdfService', () {
    final now = DateTime(2026, 11, 18, 8, 30);
    final prof = Professor(
      id: 'prof-1',
      name: 'Prof. Elena Santos',
      department: 'College of Informatics and Computing Sciences',
      pinHash: 'salt:hash',
      createdAt: now,
      updatedAt: now,
    );
    final course = Course(
      id: 'course-1',
      professorId: prof.id,
      code: 'CS 3103',
      section: 'Sec A',
      title: 'Operating Systems',
      colorToken: FolderColorToken.cobalt,
      joinCode: 'ABC123',
      createdAt: now,
      updatedAt: now,
    );
    final session = SessionRecord(
      id: 'sess-1',
      courseId: course.id,
      startedAt: now,
      closedAt: now.add(const Duration(minutes: 90)),
      createdAt: now,
      updatedAt: now,
    );

    test(
      'generates valid A4 PDF bytes for empty and mixed-status rosters',
      () async {
        final emptyBytes = await AttendancePdfService.buildAttendancePdfBytes(
          course: course,
          professor: prof,
          session: session,
          logs: const [],
        );
        expect(emptyBytes.length, greaterThan(500));
        expect(String.fromCharCodes(emptyBytes.take(4)), '%PDF');

        final logs = [
          SessionLogView(
            log: AttendanceLog(
              id: 'log-1',
              sessionId: session.id,
              studentId: 'stu-1',
              status: AttendanceStatus.present,
              method: CheckInMethod.nfc,
              tappedAt: now.add(const Duration(minutes: 2)),
              createdAt: now,
              updatedAt: now,
            ),
            student: Student(
              id: 'stu-1',
              srCode: '24-00001',
              fullName: 'Juan A. Dela Cruz',
              program: 'BS Computer Science',
              nfcUid: '04:AA:BB:CC',
              createdAt: now,
              updatedAt: now,
            ),
          ),
          SessionLogView(
            log: AttendanceLog(
              id: 'log-2',
              sessionId: session.id,
              studentId: 'stu-2',
              status: AttendanceStatus.late,
              method: CheckInMethod.qr,
              tappedAt: now.add(const Duration(minutes: 19)),
              createdAt: now,
              updatedAt: now,
            ),
            student: Student(
              id: 'stu-2',
              srCode: '24-00002',
              fullName: 'Maria Clara',
              program: 'BS Computer Science',
              createdAt: now,
              updatedAt: now,
            ),
          ),
          SessionLogView(
            log: AttendanceLog(
              id: 'log-3',
              sessionId: session.id,
              studentId: 'stu-3',
              status: AttendanceStatus.absent,
              method: CheckInMethod.manual,
              tappedAt: now.add(const Duration(minutes: 90)),
              createdAt: now,
              updatedAt: now,
            ),
            student: Student(
              id: 'stu-3',
              srCode: '24-00003',
              fullName: 'Andres Bonifacio',
              program: 'BS Computer Science',
              createdAt: now,
              updatedAt: now,
            ),
          ),
        ];

        final tempDir = await Directory.systemTemp.createTemp('taptrack_pdf_');
        try {
          final savedPath = await AttendancePdfService.saveSessionPdf(
            course: course,
            professor: prof,
            session: session,
            logs: logs,
            outputDir: tempDir,
          );
          final savedFile = File(savedPath);
          expect(await savedFile.exists(), isTrue);
          final bytes = await savedFile.readAsBytes();
          expect(String.fromCharCodes(bytes.take(4)), '%PDF');
        } finally {
          await tempDir.delete(recursive: true);
        }
      },
    );
  });
}
