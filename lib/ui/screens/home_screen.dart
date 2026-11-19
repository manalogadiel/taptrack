import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';
import 'package:taptrack/ui/widgets/register_student.dart';
import 'package:taptrack/ui/widgets/taptrack_brand_mark.dart';
import 'package:taptrack/ui/screens/course_folder_screen.dart';

/// Home dashboard with borderless Course Folders bento cards and multi-row overview.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.professor,
    required this.onCoursesChanged,
    required this.onStartAttendance,
    this.todayClock,
    this.nfcService,
  });

  final TapTrackRepository repository;
  final Professor professor;
  final NfcScannerService? nfcService;
  final VoidCallback onCoursesChanged;
  final Future<void> Function(Course course) onStartAttendance;
  final DateTime Function()? todayClock;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _loading = true;
  List<CourseFolderSummary> _folders = const [];
  List<CourseOverviewRow> _overview = const [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final now = (widget.todayClock ?? DateTime.now)();
    final folders = await widget.repository.listCourseFolderSummaries(
      widget.professor.id,
    );
    final overview = await widget.repository.listTodayOverview(
      professorId: widget.professor.id,
      day: now,
    );
    if (!mounted) return;
    setState(() {
      _folders = folders;
      _overview = overview;
      _loading = false;
    });
  }

  Future<void> _openCreateCourseSheet() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CreateCourseSheet(
        repository: widget.repository,
        professorId: widget.professor.id,
        initialColorIndex: _folders.length,
      ),
    );

    if (created == true) {
      await _loadData();
      widget.onCoursesChanged();
    }
  }

  Future<void> _openCourseFolder(Course course) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CourseFolderScreen(
          repository: widget.repository,
          professor: widget.professor,
          course: course,
          nfcService: widget.nfcService,
          onStartAttendance: widget.onStartAttendance,
        ),
      ),
    );
    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final q = _query.trim().toLowerCase();

    final visibleFolders = q.isEmpty
        ? _folders
        : _folders
              .where(
                (f) =>
                    f.course.code.toLowerCase().contains(q) ||
                    f.course.section.toLowerCase().contains(q) ||
                    f.course.title.toLowerCase().contains(q),
              )
              .toList();

    final visibleOverview = q.isEmpty
        ? _overview
        : _overview
              .where(
                (o) =>
                    o.courseCode.toLowerCase().contains(q) ||
                    o.section.toLowerCase().contains(q),
              )
              .toList();

    final profInitial = widget.professor.name.trim().isNotEmpty
        ? widget.professor.name.trim()[0].toUpperCase()
        : 'P';

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 112),
          children: [
            Row(
              children: [
                const TapTrackBrandMark(),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TapTrack',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.professor.name,
                        style: TextStyle(color: tt.textSecondary, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: tt.surfaceElevated,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    profInitial,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
              ],
            ),
            if (widget.nfcService != null)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => registerStudent(
                    context,
                    repository: widget.repository,
                    reader: widget.nfcService!,
                  ),
                  icon: const Icon(Icons.person_add_alt_1_outlined),
                  label: const Text('Register Student'),
                ),
              ),
            const SizedBox(height: 18),
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: tt.surfaceElevated,
                borderRadius: BorderRadius.circular(18),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: tt.textMuted, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      key: const Key('home_search_field'),
                      controller: _searchCtrl,
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(
                        hintText: 'Search courses, SR code, PDFs',
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  if (_query.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                      child: Icon(
                        Icons.close_rounded,
                        color: tt.textMuted,
                        size: 18,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Course Folders',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '${_folders.length} active',
                  style: TextStyle(color: tt.textSecondary, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: visibleFolders.length + 1,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.28,
                ),
                itemBuilder: (context, index) {
                  if (index == visibleFolders.length) {
                    return _AddCourseTile(onTap: _openCreateCourseSheet);
                  }
                  final summary = visibleFolders[index];
                  return _CourseFolderCard(
                    summary: summary,
                    featured: index == 0,
                    isDark: isDark,
                    onTap: () => _openCourseFolder(summary.course),
                  );
                },
              ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Today's Overview",
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  visibleOverview.length == 1
                      ? '1 subject'
                      : '${visibleOverview.length} subjects',
                  style: TextStyle(color: tt.textSecondary, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (visibleOverview.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: tt.surfaceElevated,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'No classes today',
                  style: TextStyle(color: tt.textSecondary, fontSize: 13),
                ),
              )
            else
              for (final row in visibleOverview)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _OverviewSubjectCard(row: row),
                ),
          ],
        ),
      ),
    );
  }
}

class _CourseFolderCard extends StatelessWidget {
  const _CourseFolderCard({
    required this.summary,
    required this.featured,
    required this.isDark,
    required this.onTap,
  });

  final CourseFolderSummary summary;
  final bool featured;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final course = summary.course;
    final isVivid = featured || course.colorToken == FolderColorToken.cobalt;
    final titleColor = isVivid ? Colors.white : tt.textPrimary;
    final subtitleColor = isVivid
        ? Colors.white.withValues(alpha: 0.85)
        : tt.textSecondary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: course.colorToken.folderDecoration(
          isDark: isDark,
          featured: featured,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: isVivid
                        ? Colors.white.withValues(alpha: 0.22)
                        : course.colorToken.tintColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.folder_rounded,
                    size: 18,
                    color: isVivid ? Colors.white : course.colorToken.tintColor,
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: isVivid
                        ? Colors.white
                        : (isDark
                              ? const Color(0xFF0A0C12)
                              : tt.surfaceElevated),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.north_east_rounded,
                    size: 16,
                    color: isVivid ? const Color(0xFF1D4ED8) : tt.textPrimary,
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  course.displayLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: subtitleColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${summary.pdfCount} PDFs',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: titleColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AddCourseTile extends StatelessWidget {
  const _AddCourseTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return GestureDetector(
      key: const Key('home_add_course_tile'),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: tt.surfaceElevated,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: tt.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(Icons.add_rounded, color: tt.accentLight),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: tt.surfaceHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.north_east_rounded,
                    size: 16,
                    color: tt.textSecondary,
                  ),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Course Folders',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tt.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Add New',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: tt.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewSubjectCard extends StatelessWidget {
  const _OverviewSubjectCard({required this.row});

  final CourseOverviewRow row;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: tt.surfaceElevated,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${row.courseCode} • ${row.section}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
              Text(
                row.startTimeLabel,
                style: TextStyle(
                  fontSize: 12,
                  color: tt.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _MetricColumn(
                dotColor: tt.present,
                label: 'Present',
                count: row.presentCount,
              ),
              _MetricColumn(
                dotColor: tt.late,
                label: 'Late',
                count: row.lateCount,
              ),
              _MetricColumn(
                dotColor: tt.absent,
                label: 'Absent',
                count: row.absentCount,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.dotColor,
    required this.label,
    required this.count,
  });

  final Color dotColor;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Expanded(
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: tt.textSecondary,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: tt.textPrimary,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _CreateCourseSheet extends StatefulWidget {
  const _CreateCourseSheet({
    required this.repository,
    required this.professorId,
    required this.initialColorIndex,
  });

  final TapTrackRepository repository;
  final String professorId;
  final int initialColorIndex;

  @override
  State<_CreateCourseSheet> createState() => _CreateCourseSheetState();
}

class _CreateCourseSheetState extends State<_CreateCourseSheet> {
  final _codeCtrl = TextEditingController();
  final _secCtrl = TextEditingController(text: 'Sec A');
  final _titleCtrl = TextEditingController();
  late FolderColorToken _selectedColor;

  @override
  void initState() {
    super.initState();
    _selectedColor = FolderColorToken
        .values[widget.initialColorIndex % FolderColorToken.values.length];
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _secCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'New Course Folder',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _codeCtrl,
              decoration: const InputDecoration(
                hintText: 'Course Code (e.g. CS 3103)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _secCtrl,
              decoration: const InputDecoration(
                hintText: 'Section (e.g. Sec A)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              decoration: const InputDecoration(hintText: 'Course Title'),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  'Folder Tint',
                  style: TextStyle(color: tt.textSecondary, fontSize: 12),
                ),
                const SizedBox(width: 12),
                for (final token in FolderColorToken.values)
                  GestureDetector(
                    onTap: () => setState(() => _selectedColor = token),
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: token.tintColor,
                        shape: BoxShape.circle,
                      ),
                      child: _selectedColor == token
                          ? const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: Colors.white,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: () async {
                  if (_codeCtrl.text.trim().isEmpty ||
                      _titleCtrl.text.trim().isEmpty) {
                    return;
                  }
                  await widget.repository.createCourse(
                    professorId: widget.professorId,
                    code: _codeCtrl.text,
                    section: _secCtrl.text.trim().isEmpty
                        ? 'Sec A'
                        : _secCtrl.text,
                    title: _titleCtrl.text,
                    colorToken: _selectedColor,
                  );
                  if (context.mounted) Navigator.of(context).pop(true);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: tt.primaryActionBg,
                  foregroundColor: tt.primaryActionFg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text('Create Folder'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
