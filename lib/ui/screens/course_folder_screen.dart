import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/screens/pdf_viewer_screen.dart';
import 'package:taptrack/ui/widgets/register_student.dart';
import 'package:taptrack/ui/widgets/sliding_selector.dart';

/// Course detail folder showing past Attendance Sessions and enrolled Students.
class CourseFolderScreen extends StatefulWidget {
  const CourseFolderScreen({
    super.key,
    required this.repository,
    required this.professor,
    required this.course,
    required this.onStartAttendance,
    this.nfcService,
  });

  final TapTrackRepository repository;
  final Professor professor;
  final Course course;
  final NfcScannerService? nfcService;
  final Future<void> Function(Course course) onStartAttendance;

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

  Future<void> _registerStudent() async {
    final student = await registerStudent(
      context,
      repository: widget.repository,
      reader: widget.nfcService!,
      course: widget.course,
    );
    if (student != null && mounted) await _loadFolder();
  }

  Future<void> _selectStudents() async {
    final enrolled = _students.map((student) => student.id).toSet();
    final students = (await widget.repository.listStudents())
        .where((student) => !enrolled.contains(student.id))
        .toList();
    if (!mounted) return;
    final selected = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _StudentPicker(students: students),
    );
    if (selected == null || !mounted) return;
    try {
      await widget.repository.enrollStudents(widget.course.id, selected);
      await _loadFolder();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Enrollment failed')));
      }
    }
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
              SlidingSelector(
                labels: const ['Sessions', 'Students'],
                index: _segment,
                onSelect: (index) => setState(() => _segment = index),
              ),
              if (_segment == 1)
                Wrap(
                  spacing: 8,
                  children: [
                    if (widget.nfcService != null)
                      TextButton.icon(
                        onPressed: _registerStudent,
                        icon: const Icon(Icons.nfc_rounded),
                        label: const Text('Register Student'),
                      ),
                    TextButton.icon(
                      onPressed: _loading ? null : _selectStudents,
                      icon: const Icon(Icons.group_add_outlined),
                      label: const Text('Select Students'),
                    ),
                  ],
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
        child: Text('No sessions', style: TextStyle(color: tt.textSecondary)),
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
                      s.isOpen ? 'Active' : 'Finalized',
                      style: TextStyle(
                        color: s.isOpen ? tt.present : tt.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (!s.isOpen)
                IconButton(
                  tooltip: 'View PDF',
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
                  onPressed: () => _previewSessionPdf(s),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildStudentsList(TapTrackColors tt) {
    if (_students.isEmpty) {
      return Center(
        child: Text(
          'No students',
          textAlign: TextAlign.center,
          style: TextStyle(color: tt.textSecondary),
        ),
      );
    }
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
                      '${student.srCode} • ${student.section.isEmpty ? student.program : student.section}',
                      style: TextStyle(color: tt.textSecondary, fontSize: 12),
                    ),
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

class _StudentPicker extends StatefulWidget {
  const _StudentPicker({required this.students});
  final List<Student> students;

  @override
  State<_StudentPicker> createState() => _StudentPickerState();
}

class _StudentPickerState extends State<_StudentPicker> {
  final _picked = <String>{};
  String? _section;

  @override
  Widget build(BuildContext context) {
    final sections =
        widget.students
            .map((student) => student.section)
            .where((section) => section.isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final visible = widget.students
        .where((student) => _section == null || student.section == _section)
        .toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * .72,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Select Students',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: '',
                decoration: const InputDecoration(labelText: 'Section'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('All Sections'),
                  ),
                  for (final section in sections)
                    DropdownMenuItem(value: section, child: Text(section)),
                ],
                onChanged: (value) =>
                    setState(() => _section = value == '' ? null : value),
              ),
              if (_section != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(
                      () =>
                          _picked.addAll(visible.map((student) => student.id)),
                    ),
                    child: const Text('Select Section'),
                  ),
                ),
              Expanded(
                child: visible.isEmpty
                    ? const Center(child: Text('No students'))
                    : ListView.builder(
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final student = visible[index];
                          return CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(student.fullName),
                            subtitle: Text(
                              '${student.srCode}  ${student.section}',
                            ),
                            value: _picked.contains(student.id),
                            onChanged: (selected) => setState(() {
                              if (selected == true) {
                                _picked.add(student.id);
                              } else {
                                _picked.remove(student.id);
                              }
                            }),
                          );
                        },
                      ),
              ),
              FilledButton(
                onPressed: _picked.isEmpty
                    ? null
                    : () => Navigator.of(context).pop(_picked),
                child: Text('Enroll (${_picked.length})'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
