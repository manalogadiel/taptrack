/// Domain enums and immutable models for TapTrack.
library;

enum AppRole {
  student('student'),
  professor('professor');

  const AppRole(this.storageValue);
  final String storageValue;

  static AppRole? fromStorage(String? value) {
    for (final role in values) {
      if (role.storageValue == value) return role;
    }
    return null;
  }
}

enum AttendanceStatus {
  present('present', 'Present'),
  late('late', 'Late'),
  absent('absent', 'Absent');

  const AttendanceStatus(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static AttendanceStatus fromDb(String value) {
    return values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => AttendanceStatus.present,
    );
  }
}

enum CheckInMethod {
  nfc('nfc', 'NFC'),
  qr('qr', 'QR'),
  manual('manual', 'Manual');

  const CheckInMethod(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static CheckInMethod fromDb(String value) {
    return values.firstWhere(
      (m) => m.dbValue == value,
      orElse: () => CheckInMethod.manual,
    );
  }
}

enum TapStatus {
  checkedIn,
  duplicate,
  unregisteredCard,
  unregisteredNeedsEnroll,
}

enum FolderColorToken {
  cobalt('cobalt'),
  coral('coral'),
  indigo('indigo'),
  mint('mint');

  const FolderColorToken(this.dbValue);
  final String dbValue;

  static FolderColorToken fromDb(String? value) {
    for (final token in values) {
      if (token.dbValue == value) return token;
    }
    return FolderColorToken.cobalt;
  }
}

class Professor {
  const Professor({
    required this.id,
    required this.name,
    required this.department,
    this.email,
    required this.pinHash,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String department;
  final String? email;
  final String pinHash;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class Course {
  const Course({
    required this.id,
    required this.professorId,
    required this.code,
    required this.section,
    required this.title,
    required this.colorToken,
    required this.joinCode,
    this.graceMinutes = 15,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String professorId;
  final String code;
  final String section;
  final String title;
  final FolderColorToken colorToken;
  final String joinCode;
  final int graceMinutes;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get displayLabel => '$code • $section';
}

class ScheduleItem {
  const ScheduleItem({
    required this.id,
    required this.courseId,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.room,
    this.courseCode,
    this.courseSection,
    this.courseTitle,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String courseId;

  /// ISO weekday: 1 = Mon .. 7 = Sun.
  final int dayOfWeek;

  /// 24-hour `HH:mm`.
  final String startTime;

  /// 24-hour `HH:mm`.
  final String endTime;
  final String room;
  final String? courseCode;
  final String? courseSection;
  final String? courseTitle;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class StudentName {
  const StudentName({
    required this.first,
    required this.last,
    this.middleInitial = '',
    this.suffix = '',
  });

  final String first;
  final String last;
  final String middleInitial;
  final String suffix;

  String get fullName => [
    first,
    middleInitial,
    last,
    suffix,
  ].where((part) => part.isNotEmpty).join(' ');
}

List<String> parseStudentSections(String value) {
  final sections = <String, String>{};
  for (final raw in value.split(RegExp(r'[,;\n]'))) {
    final section = raw.trim();
    if (section.isNotEmpty) {
      sections.putIfAbsent(studentSectionKey(section), () => section);
    }
  }
  return sections.values.toList();
}

String studentSectionKey(String value) => value
    .trim()
    .toLowerCase()
    .replaceFirst(RegExp(r'^(?:section|sec\.?)[\s-]+(?=\S)'), '')
    .replaceAll(RegExp(r'\s+'), ' ');

class Student {
  const Student({
    required this.id,
    required this.srCode,
    required this.fullName,
    required this.program,
    this.nfcUid,
    this.nfcUidHash,
    this.section = '',
    this.nameParts,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String srCode;
  final String fullName;
  final String program;
  final String? nfcUid;
  final String? nfcUidHash;
  final String section;
  final StudentName? nameParts;
  List<String> get sections => parseStudentSections(section);
  final DateTime createdAt;
  final DateTime updatedAt;
}

class Enrollment {
  const Enrollment({
    required this.id,
    required this.courseId,
    required this.studentId,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String courseId;
  final String studentId;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class SessionRecord {
  const SessionRecord({
    required this.id,
    required this.courseId,
    required this.startedAt,
    this.closedAt,
    this.lateCutoffMinutes = 15,
    this.pdfPath,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String courseId;
  final DateTime startedAt;
  final DateTime? closedAt;
  final int lateCutoffMinutes;
  final String? pdfPath;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isOpen => closedAt == null;
}

class AttendanceLog {
  const AttendanceLog({
    required this.id,
    required this.sessionId,
    required this.studentId,
    required this.status,
    required this.method,
    required this.tappedAt,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String sessionId;
  final String studentId;
  final AttendanceStatus status;
  final CheckInMethod method;
  final DateTime tappedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class CourseFolderSummary {
  const CourseFolderSummary({
    required this.course,
    required this.pdfCount,
    required this.enrolledCount,
  });

  final Course course;
  final int pdfCount;
  final int enrolledCount;
}

class CourseOverviewRow {
  const CourseOverviewRow({
    required this.courseId,
    required this.courseCode,
    required this.section,
    required this.startTimeLabel,
    required this.presentCount,
    required this.lateCount,
    required this.absentCount,
  });

  final String courseId;
  final String courseCode;
  final String section;
  final String startTimeLabel;
  final int presentCount;
  final int lateCount;
  final int absentCount;
}

class SessionLogView {
  const SessionLogView({required this.log, required this.student});

  final AttendanceLog log;
  final Student student;
}

class StoredSessionReport {
  const StoredSessionReport({
    required this.session,
    required this.course,
    required this.presentCount,
    required this.lateCount,
    required this.absentCount,
  });

  final SessionRecord session;
  final Course course;
  final int presentCount;
  final int lateCount;
  final int absentCount;
}

class TapResult {
  const TapResult({
    required this.status,
    this.student,
    this.attendanceStatus,
    this.nfcUid,
    this.tappedAt,
  });

  final TapStatus status;
  final Student? student;
  final AttendanceStatus? attendanceStatus;
  final String? nfcUid;
  final DateTime? tappedAt;
}

class SessionSummary {
  const SessionSummary({
    required this.session,
    required this.presentCount,
    required this.lateCount,
    required this.absentCount,
    required this.enrolledCount,
  });

  final SessionRecord session;
  final int presentCount;
  final int lateCount;
  final int absentCount;
  final int enrolledCount;
}

class SchedielDraft {
  const SchedielDraft({
    required this.courseCode,
    required this.section,
    required this.courseTitle,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.room,
  });

  final String courseCode;
  final String section;
  final String courseTitle;
  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final String room;
}
