import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/pdf/attendance_pdf_service.dart';
import 'package:taptrack/ui/screens/pdf_viewer_screen.dart';
import 'package:taptrack/ui/screens/roster_picker_screen.dart';
import 'package:taptrack/ui/widgets/sliding_selector.dart';
import 'package:taptrack/ui/widgets/student_section_details.dart';

/// Course detail folder showing past Attendance Sessions and enrolled Students.
class CourseFolderScreen extends StatefulWidget {
  const CourseFolderScreen({
    super.key,
    required this.repository,
    required this.professor,
    required this.course,
    required this.onStartAttendance,
    this.onRosterChanged,
  });

  final TapTrackRepository repository;
  final Professor professor;
  final Course course;
  final Future<void> Function(Course course) onStartAttendance;
  final VoidCallback? onRosterChanged;

  @override
  State<CourseFolderScreen> createState() => _CourseFolderScreenState();
}

class _CourseFolderScreenState extends State<CourseFolderScreen> {
  int _segment = 0; // 0 = Sessions, 1 = Students
  bool _loading = true;
  List<SessionRecord> _sessions = const [];
  List<Student> _students = const [];

  @override
  void initState() {
    super.initState();
    _loadFolder();
  }

  Future<void> _loadFolder() async {
    final sessions = await widget.repository.listSessionsByCourse(
      widget.course.id,
    );
    final students = await widget.repository.listStudentsByCourse(
      widget.course.id,
    );
    if (!mounted) return;
    setState(() {
      _sessions = sessions;
      _students = students;
      _loading = false;
    });
  }

  Future<Uint8List?> _loadLogo() async {
    try {
      final data = await rootBundle.load('assets/images/bsu_logo.jpg');
      return data.buffer.asUint8List();
    } catch (_) {
      return null;
    }
  }

  Future<void> _previewSessionPdf(SessionRecord session) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PdfViewerScreen(
            repository: widget.repository,
            professor: widget.professor,
            course: widget.course,
            session: session,
          ),
        ),
      );

  Future<void> _shareSessionPdf(SessionRecord session) async {
    final logs = await widget.repository.listSessionLogs(session.id);
    final logo = await _loadLogo();
    final path = await AttendancePdfService.saveSessionPdf(
      course: widget.course,
      professor: widget.professor,
      session: session,
      logs: logs,
      logoBytes: logo,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path)],
        text: '${widget.course.displayLabel} Attendance Sheet',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final courseTint = widget.course.colorToken.resolvedTint(isDark: isDark);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    icon: const Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: courseTint,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.course.displayLabel,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          widget.course.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: tt.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? tt.surfaceElevated : tt.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: tt.borderSubtle),
                    ),
                    child: Text(
                      widget.course.joinCode,
                      style: TextStyle(
                        color: tt.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  key: const Key('folder_start_attendance_btn'),
                  onPressed: () async {
                    await widget.onStartAttendance(widget.course);
                    await _loadFolder();
                  },
                  icon: const Icon(Icons.contactless_rounded, size: 20),
                  label: const Text(
                    'Start Attendance',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SlidingSelector(
                labels: const ['Sessions', 'Students'],
                index: _segment,
                height: 38,
                onSelect: (index) => setState(() => _segment = index),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _segment == 0
                    ? _buildSessionsList(tt, isDark)
                    : _buildStudentsList(tt, isDark),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSessionsList(TapTrackColors tt, bool isDark) {
    if (_sessions.isEmpty) {
      return Center(
        child: Text(
          'No recorded attendance sessions yet.',
          style: TextStyle(color: tt.textSecondary),
        ),
      );
    }
    return ListView.separated(
      itemCount: _sessions.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final s = _sessions[idx];
        final d = s.startedAt;
        final dateStr =
            '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isDark ? tt.surfaceElevated : tt.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tt.borderSubtle),
          ),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: s.isOpen ? tt.present : tt.textMuted,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dateStr,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.isOpen ? 'Active Session' : 'Attendance Sheet',
                      style: TextStyle(
                        color: s.isOpen ? tt.present : tt.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Preview PDF',
                icon: Icon(
                  Icons.picture_as_pdf_rounded,
                  size: 20,
                  color: tt.textSecondary,
                ),
                onPressed: () => _previewSessionPdf(s),
              ),
              IconButton(
                tooltip: 'Share PDF',
                icon: Icon(
                  Icons.ios_share_rounded,
                  size: 20,
                  color: tt.textSecondary,
                ),
                onPressed: () => _shareSessionPdf(s),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _addStudents() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => RosterPickerScreen(
          repository: widget.repository,
          course: widget.course,
        ),
      ),
    );
    if (!mounted || changed != true) return;
    widget.onRosterChanged?.call();
    await _loadFolder();
  }

  Widget _buildStudentsList(TapTrackColors tt, bool isDark) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: OutlinedButton.icon(
          onPressed: _addStudents,
          icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
          label: const Text('Add students'),
        ),
      ),
      const SizedBox(height: 12),
      Expanded(
        child: _students.isEmpty
            ? Center(
                child: Text(
                  'No students enrolled yet.',
                  style: TextStyle(color: tt.textSecondary),
                ),
              )
            : _buildRoster(tt, isDark),
      ),
    ],
  );

  Widget _buildRoster(TapTrackColors tt, bool isDark) {
    return ListView.separated(
      itemCount: _students.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final student = _students[idx];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: isDark ? tt.surfaceElevated : tt.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tt.borderSubtle),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.fullName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${student.srCode} • ${student.program}',
                      style: TextStyle(color: tt.textSecondary, fontSize: 12),
                    ),
                    if (student.sections.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      DefaultTextStyle(
                        style: TextStyle(color: tt.textSecondary, fontSize: 12),
                        child: StudentSectionDetails(student: student),
                      ),
                    ],
                  ],
                ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: student.nfcUid != null ? tt.present : tt.textMuted,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
