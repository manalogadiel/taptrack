import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/ui/screens/course_folder_screen.dart';
import 'package:taptrack/ui/widgets/profile_avatar.dart';

/// Home dashboard with borderless Course Folders bento cards and multi-row overview.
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
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    widget.professor.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -.35,
                    ),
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
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context);
                  final minHeight = 74 + textScale.scale(36);
                  final tileHeight = ((constraints.maxWidth - 12) / 2 / 1.28)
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
    final isVivid = course.colorToken.cardFill != null;
    const ink = Color(0xFF181818);
    final titleColor = isVivid ? ink : tt.textPrimary;
    final subtitleColor = isVivid ? ink : tt.textSecondary;

    return GestureDetector(
      onTap: onTap,
      child: Container(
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
                    color: isVivid ? ink : course.colorToken.tintColor,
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
                    color: isVivid ? ink : tt.textPrimary,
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
        decoration: FolderColorToken.mint.folderDecoration(
          isDark: Theme.of(context).brightness == Brightness.dark,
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

class _TapTrackMark extends StatelessWidget {
  const _TapTrackMark();

  @override
  Widget build(BuildContext context) {
    final colors = context.tt;
    return Semantics(
      label: 'TapTrack',
      image: true,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.contactless_rounded,
              color: colors.textPrimary,
              size: 21,
            ),
            const SizedBox(width: 4),
            Text(
              'TapTrack',
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
                letterSpacing: -.45,
              ),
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
      padding: const EdgeInsets.fromLTRB(17, 15, 17, 14),
      decoration: BoxDecoration(
        color: tt.surfaceElevated,
        borderRadius: BorderRadius.circular(29),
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
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 10),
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
          const SizedBox(height: 11),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _OverviewMetric(
                status: _OverviewStatus.present,
                color: tt.present,
                count: row.presentCount,
              ),
              _OverviewMetric(
                status: _OverviewStatus.late,
                color: tt.late,
                count: row.lateCount,
              ),
              _OverviewMetric(
                status: _OverviewStatus.absent,
                color: tt.absent,
                count: row.absentCount,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _OverviewStatus { present, late, absent }

class _OverviewMetric extends StatelessWidget {
  const _OverviewMetric({
    required this.status,
    required this.color,
    required this.count,
  });

  final _OverviewStatus status;
  final Color color;
  final int count;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final label = switch (status) {
      _OverviewStatus.present => 'Present',
      _OverviewStatus.late => 'Late',
      _OverviewStatus.absent => 'Absent',
    };
    return Expanded(
      child: Wrap(
        spacing: 5,
        runSpacing: 3,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ExcludeSemantics(
            child: SizedBox.square(
              dimension: 22,
              child: CustomPaint(painter: _AttendanceGlyph(status, color)),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(color: tt.textSecondary, fontSize: 12),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                '$count',
                style: TextStyle(
                  color: tt.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttendanceGlyph extends CustomPainter {
  const _AttendanceGlyph(this.status, this.color);

  final _OverviewStatus status;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(7)),
      Paint()..color = color.withValues(alpha: .13),
    );
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.65
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    switch (status) {
      case _OverviewStatus.present:
        canvas.drawPath(
          Path()
            ..moveTo(6.5, 11)
            ..lineTo(9.5, 14)
            ..lineTo(15.5, 8),
          pen,
        );
      case _OverviewStatus.late:
        canvas.drawCircle(const Offset(11, 11), 5.6, pen);
        canvas.drawPath(
          Path()
            ..moveTo(11, 8)
            ..lineTo(11, 11)
            ..lineTo(13, 12),
          pen,
        );
      case _OverviewStatus.absent:
        canvas.drawLine(const Offset(8, 8), const Offset(14, 14), pen);
        canvas.drawLine(const Offset(14, 8), const Offset(8, 14), pen);
    }
  }

  @override
  bool shouldRepaint(covariant _AttendanceGlyph oldDelegate) =>
      status != oldDelegate.status || color != oldDelegate.color;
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
