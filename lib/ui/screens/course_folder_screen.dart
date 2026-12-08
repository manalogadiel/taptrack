import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/pdf/attendance_pdf_service.dart';
import 'package:taptrack/ui/screens/pdf_viewer_screen.dart';
import 'package:taptrack/ui/screens/roster_picker_screen.dart';
import 'package:taptrack/ui/widgets/sculpted_folder.dart';
import 'package:taptrack/ui/widgets/sliding_selector.dart';
import 'package:taptrack/ui/widgets/student_section_details.dart';
import 'package:taptrack/ui/widgets/taptrack_logo.dart';

/// Course detail folder showing a sculpted vibrant course banner, past
/// Attendance Sessions, and enrolled Students.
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
    final accent = widget.course.colorToken.resolvedTint(isDark: isDark);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Material(
                    color: tt.surfaceElevated,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: IconButton(
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        size: 18,
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: tt.surfaceElevated,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      widget.course.joinCode,
                      style: TextStyle(
                        fontFamily: AppTheme.displayFamily,
                        color: tt.textPrimary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: tt.cardShadow(isDark: isDark),
                ),
                child: TonalCardSurface(
                  topColor: widget.course.colorToken.surfaceTint(
                    isDark: isDark,
                  ),
                  bottomColor: widget.course.colorToken.surfaceTintBottom(
                    isDark: isDark,
                  ),
                  borderRadius: BorderRadius.circular(22),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            DarkIconMedallion(
                              icon: Icons.folder_rounded,
                              size: 36,
                              iconSize: 18,
                              backgroundColor: accent.withValues(
                                alpha: isDark ? 0.24 : 0.16,
                              ),
                              iconColor: accent,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.course.displayLabel,
                                    style: TextStyle(
                                      fontFamily: AppTheme.displayFamily,
                                      color: tt.textPrimary,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.45,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.course.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: tt.textSecondary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          height: 46,
                          child: FilledButton.icon(
                            key: const Key('folder_start_attendance_btn'),
                            style: FilledButton.styleFrom(
                              backgroundColor: tt.primaryActionBg,
                              foregroundColor: tt.primaryActionFg,
                            ),
                            onPressed: () async {
                              await widget.onStartAttendance(widget.course);
                              await _loadFolder();
                            },
                            icon: TapTrackLogo(
                              color: tt.primaryActionFg,
                              size: 20,
                            ),
                            label: const Text('Start Attendance'),
                          ),
                        ),
                      ],
                    ),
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
    return SingleChildScrollView(
      child: Container(
        decoration: BoxDecoration(
          color: tt.surface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: tt.cardShadow(isDark: isDark),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < _sessions.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 0.6,
                  indent: 64,
                  endIndent: 18,
                  color: tt.hairline,
                ),
              _buildSessionRow(tt, isDark, _sessions[i]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSessionRow(TapTrackColors tt, bool isDark, SessionRecord s) {
    final d = s.startedAt;
    final dateStr =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          DarkIconMedallion(
            icon: Icons.description_rounded,
            size: 36,
            iconSize: 17,
            backgroundColor: isDark ? tt.canvas : tt.surfaceElevated,
            iconColor: s.isOpen ? tt.present : tt.accent,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dateStr,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFamily,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: tt.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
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
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text('${_students.length} ENROLLED', style: AppTheme.eyebrow(tt)),
          TextButton.icon(
            onPressed: _addStudents,
            style: TextButton.styleFrom(foregroundColor: tt.accent),
            icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
            label: const Text('Add students'),
          ),
        ],
      ),
      const SizedBox(height: 6),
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
    return SingleChildScrollView(
      child: Container(
        decoration: BoxDecoration(
          color: tt.surface,
          borderRadius: BorderRadius.circular(24),
          boxShadow: tt.cardShadow(isDark: isDark),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < _students.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  thickness: 0.6,
                  indent: 18,
                  endIndent: 18,
                  color: tt.hairline,
                ),
              _buildStudentRow(tt, _students[i]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStudentRow(TapTrackColors tt, Student student) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.fullName,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFamily,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: tt.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${student.srCode} • ${student.program}',
                  style: TextStyle(
                    color: tt.textSecondary,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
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
              color: student.nfcUid != null ? tt.present : tt.surfaceHighest,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}
