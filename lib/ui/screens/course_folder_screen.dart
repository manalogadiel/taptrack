import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/pdf/attendance_pdf_service.dart';
import 'package:taptrack/ui/screens/pdf_viewer_screen.dart';
import 'package:taptrack/ui/screens/roster_picker_screen.dart';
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
                          style: TextStyle(
                            color: tt.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: tt.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      widget.course.joinCode,
                      style: TextStyle(
                        color: tt.textSecondary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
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
                  style: FilledButton.styleFrom(
                    backgroundColor: tt.primaryActionBg,
                    foregroundColor: tt.primaryActionFg,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.contactless_rounded, size: 20),
                  label: const Text(
                    'Start Attendance',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: tt.surfaceElevated,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    _SegmentButton(
                      label: 'Sessions',
                      selected: _segment == 0,
                      onTap: () => setState(() => _segment = 0),
                    ),
                    _SegmentButton(
                      label: 'Students',
                      selected: _segment == 1,
                      onTap: () => setState(() => _segment = 1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _segment == 0
                    ? _buildSessionsList(tt)
                    : _buildStudentsList(tt),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSessionsList(TapTrackColors tt) {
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
            color: tt.surfaceElevated,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: [
              Icon(
                Icons.description_rounded,
                size: 20,
                color: s.isOpen ? tt.present : tt.textSecondary,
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
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 20),
                onPressed: () => _previewSessionPdf(s),
              ),
              IconButton(
                tooltip: 'Share PDF',
                icon: const Icon(Icons.ios_share_rounded, size: 20),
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

  Widget _buildStudentsList(TapTrackColors tt) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: FilledButton.tonalIcon(
          onPressed: _addStudents,
          icon: const Icon(Icons.person_add_alt_1_rounded),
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
            : _buildRoster(tt),
      ),
    ],
  );

  Widget _buildRoster(TapTrackColors tt) {
    return ListView.separated(
      itemCount: _students.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final student = _students[idx];
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: tt.surfaceElevated,
            borderRadius: BorderRadius.circular(18),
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

class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          height: 38,
          decoration: BoxDecoration(
            color: selected ? tt.surfaceHighest : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? tt.textPrimary : tt.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
