import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/ui/screens/course_folder_screen.dart';
import 'package:taptrack/ui/widgets/profile_avatar.dart';

/// Home dashboard with Course Folders bento cards and multi-row overview.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.repository,
    required this.professor,
    required this.onCoursesChanged,
    required this.onStartAttendance,
    this.todayClock,
    this.profilePhoto,
  });

  final TapTrackRepository repository;
  final Professor professor;
  final VoidCallback onCoursesChanged;
  final Future<void> Function(Course course) onStartAttendance;
  final DateTime Function()? todayClock;
  final Uint8List? profilePhoto;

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
          onStartAttendance: widget.onStartAttendance,
          onRosterChanged: widget.onCoursesChanged,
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

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 112),
          children: [
            Row(
              children: [
                ProfileAvatar(
                  name: widget.professor.name,
                  photo: widget.profilePhoto,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.professor.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -.35,
                        ),
                      ),
                      if (widget.professor.department.isNotEmpty)
                        Text(
                          widget.professor.department,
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
                const SizedBox(width: 12),
                const _TapTrackMark(),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              height: 48,
              decoration: BoxDecoration(
                color: isDark ? tt.surfaceElevated : tt.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: tt.borderSubtle),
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
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Course Folders',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  '${_folders.length} active',
                  style: TextStyle(
                    color: tt.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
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
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context);
                  final minHeight = 82 + textScale.scale(40);
                  final tileHeight = ((constraints.maxWidth - 12) / 2 / 1.24)
                      .clamp(minHeight, minHeight + 78);
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: visibleFolders.length + 1,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent: tileHeight,
                    ),
                    itemBuilder: (context, index) {
                      if (index == visibleFolders.length) {
                        return _AddCourseTile(onTap: _openCreateCourseSheet);
                      }
                      final summary = visibleFolders[index];
                      return _CourseFolderCard(
                        summary: summary,
                        isDark: isDark,
                        onTap: () => _openCourseFolder(summary.course),
                      );
                    },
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
                  style: TextStyle(
                    color: tt.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (visibleOverview.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? tt.surfaceElevated : tt.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: tt.borderSubtle),
                ),
                child: Text(
                  'No classes scheduled today. Open Schedule or start an attendance scan directly.',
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
    required this.isDark,
    required this.onTap,
  });

  final CourseFolderSummary summary;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final course = summary.course;
    final tint = course.colorToken.resolvedTint(isDark: isDark);

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(15),
          decoration: course.colorToken.folderDecoration(isDark: isDark),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: tint.withValues(alpha: isDark ? 0.18 : 0.12),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(Icons.folder_rounded, size: 19, color: tint),
                  ),
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: isDark
                          ? tt.surface.withValues(alpha: 0.72)
                          : tt.surfaceElevated,
                      shape: BoxShape.circle,
                      border: Border.all(color: tt.borderSubtle),
                    ),
                    child: Icon(
                      Icons.north_east_rounded,
                      size: 15,
                      color: tt.textSecondary,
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
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.35,
                      color: tt.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${summary.pdfCount} PDFs',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: tt.textSecondary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
          ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('home_add_course_tile'),
        onTap: onTap,
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: tt.textMuted.withValues(alpha: isDark ? 0.42 : 0.36),
            radius: 22,
          ),
          child: Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              color: isDark
                  ? tt.surface.withValues(alpha: 0.65)
                  : tt.surface.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(22),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: tt.accent.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(Icons.add_rounded, color: tt.accent),
                    ),
                    Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: tt.surfaceElevated,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.north_east_rounded,
                        size: 15,
                        color: tt.textSecondary,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Add New',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.35,
                        color: tt.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Course Folders',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        color: tt.textSecondary,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.6),
          Radius.circular(radius),
        ),
      );
    const dash = 6.0;
    const gap = 5.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dash).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

class _TapTrackMark extends StatelessWidget {
  const _TapTrackMark();

  @override
  Widget build(BuildContext context) {
    final colors = context.tt;
    return Semantics(
      label: 'TapTrack',
      image: true,
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: colors.accent.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.contactless_rounded,
                color: colors.accent,
                size: 17,
              ),
              const SizedBox(width: 5),
              Text(
                'TapTrack',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.35,
                ),
              ),
            ],
          ),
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: isDark ? tt.surfaceElevated : tt.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: tt.borderSubtle),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  row.section.isEmpty
                      ? row.courseCode
                      : '${row.courseCode}  ${row.section}',
                  style: TextStyle(
                    color: tt.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.25,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: tt.surfaceHighest.withValues(alpha: isDark ? 0.8 : 0.7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  row.startTimeLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: tt.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _metric(tt, dot: tt.present, label: 'Present', count: row.presentCount),
              _metric(tt, dot: tt.late, label: 'Late', count: row.lateCount),
              _metric(tt, dot: tt.absent, label: 'Absent', count: row.absentCount),
            ],
          ),
        ],
      ),
    );
  }

  static Widget _metric(
    TapTrackColors tt, {
    required Color dot,
    required String label,
    required int count,
  }) {
    return Expanded(
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: tt.textSecondary, fontSize: 12),
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '$count',
            style: TextStyle(
              color: tt.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          6,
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
                  style: TextStyle(color: tt.textSecondary, fontSize: 12.5),
                ),
                const SizedBox(width: 12),
                for (final token in FolderColorToken.values)
                  GestureDetector(
                    onTap: () => setState(() => _selectedColor = token),
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: token.resolvedTint(isDark: isDark),
                        shape: BoxShape.circle,
                        border: _selectedColor == token
                            ? Border.all(color: tt.textPrimary, width: 2)
                            : null,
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
                child: const Text('Create Folder'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
