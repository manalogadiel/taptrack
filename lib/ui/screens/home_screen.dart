import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/core/utils/date_labels.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/ui/screens/course_folder_screen.dart';
import 'package:taptrack/ui/widgets/profile_avatar.dart';
import 'package:taptrack/ui/widgets/taptrack_brand_mark.dart';

/// Home dashboard leading with urgent Today's Overview above Course Folders.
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
  static const _collapsedFolderLimit = 6;

  final _searchCtrl = TextEditingController();
  Timer? _clockTimer;
  String _query = '';
  bool _loading = true;
  bool _showAllFolders = false;
  List<CourseFolderSummary> _folders = const [];
  List<CourseOverviewRow> _overview = const [];
  List<ScheduleItem> _todaySchedules = const [];

  @override
  void initState() {
    super.initState();
    _loadData();
    if (widget.todayClock == null) {
      _clockTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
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
    final todaySchedules = await widget.repository.listSchedulesForDay(
      widget.professor.id,
      now.weekday,
    );
    if (!mounted) return;
    setState(() {
      _folders = folders;
      _overview = overview;
      _todaySchedules = todaySchedules;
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

    final now = (widget.todayClock ?? DateTime.now)();
    final nowMinutes = now.hour * 60 + now.minute;
    final courseById = {for (final f in _folders) f.course.id: f.course};
    final schedulesByCourse = <String, List<ScheduleItem>>{};
    for (final s in _todaySchedules) {
      schedulesByCourse.putIfAbsent(s.courseId, () => []).add(s);
    }
    final overviewEntries = [
      for (final row in visibleOverview)
        _OverviewEntry.from(
          row: row,
          course: courseById[row.courseId],
          schedules: schedulesByCourse[row.courseId] ?? const [],
          nowMinutes: nowMinutes,
        ),
    ];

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
            const SizedBox(height: 20),
            Text(
              longDate(now),
              style: TextStyle(
                color: tt.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "Today's Overview",
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  overviewEntries.length == 1
                      ? '1 class'
                      : '${overviewEntries.length} classes',
                  style: TextStyle(color: tt.textSecondary, fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (overviewEntries.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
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
              _TodayOverviewDeck(
                entries: overviewEntries,
                onOpenCourse: _openCourseFolder,
                onScanCourse: (course) async {
                  await widget.onStartAttendance(course);
                  await _loadData();
                },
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
            const SizedBox(height: 10),
            Container(
              height: 46,
              decoration: BoxDecoration(
                color: tt.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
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
                        hintText: 'Search courses',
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
            const SizedBox(height: 12),
            if (!_loading) ...[
              LayoutBuilder(
                builder: (context, constraints) {
                  final canCollapseFolders =
                      q.isEmpty &&
                      visibleFolders.length > _collapsedFolderLimit;
                  final shownFolders = canCollapseFolders && !_showAllFolders
                      ? visibleFolders.take(_collapsedFolderLimit).toList()
                      : visibleFolders;
                  final showAddTile = !canCollapseFolders || _showAllFolders;
                  final textScale = MediaQuery.textScalerOf(context);
                  final minHeight = 74 + textScale.scale(36);
                  final tileHeight = ((constraints.maxWidth - 12) / 2 / 1.28)
                      .clamp(minHeight, minHeight + 78);
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: shownFolders.length + (showAddTile ? 1 : 0),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      mainAxisExtent: tileHeight,
                    ),
                    itemBuilder: (context, index) {
                      if (index == shownFolders.length) {
                        return _AddCourseTile(onTap: _openCreateCourseSheet);
                      }
                      final summary = shownFolders[index];
                      return _CourseFolderCard(
                        summary: summary,
                        isDark: isDark,
                        onTap: () => _openCourseFolder(summary.course),
                      );
                    },
                  );
                },
              ),
              if (q.isEmpty &&
                  visibleFolders.length > _collapsedFolderLimit) ...[
                const SizedBox(height: 12),
                Material(
                  color: isDark ? tt.surfaceElevated : tt.surface,
                  borderRadius: BorderRadius.circular(999),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const Key('home_toggle_folders_btn'),
                    onTap: () =>
                        setState(() => _showAllFolders = !_showAllFolders),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _showAllFolders
                                ? 'Show less'
                                : 'Show all (${visibleFolders.length})',
                            style: TextStyle(
                              color: tt.textPrimary,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            _showAllFolders
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: tt.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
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
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  summary.pdfCount == 1
                      ? '1 sheet'
                      : '${summary.pdfCount} sheets',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: subtitleColor,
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
            TapTrackLogo(
              color: colors.textPrimary,
              size: 22,
            ),
            const SizedBox(width: 5),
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

enum _ClassPhase { current, upcoming, finished }

class _OverviewEntry {
  const _OverviewEntry({
    required this.row,
    required this.course,
    required this.phase,
    required this.hasSchedule,
    this.endTimeLabel,
    this.room,
  });

  final CourseOverviewRow row;
  final Course? course;
  final _ClassPhase phase;
  final bool hasSchedule;
  final String? endTimeLabel;
  final String? room;

  String get title => row.courseCode;

  int get totalChecked => row.presentCount + row.lateCount + row.absentCount;

  factory _OverviewEntry.from({
    required CourseOverviewRow row,
    required Course? course,
    required List<ScheduleItem> schedules,
    required int nowMinutes,
  }) {
    if (schedules.isEmpty) {
      return _OverviewEntry(
        row: row,
        course: course,
        phase: _ClassPhase.finished,
        hasSchedule: false,
      );
    }

    ScheduleItem? chosen;
    _ClassPhase? chosenPhase;
    for (final sch in schedules) {
      final phase = _phaseFor(sch, nowMinutes);
      if (phase == _ClassPhase.current) {
        chosen = sch;
        chosenPhase = _ClassPhase.current;
        break;
      }
      if (phase == _ClassPhase.upcoming && chosenPhase == null) {
        chosen = sch;
        chosenPhase = _ClassPhase.upcoming;
      }
    }
    chosen ??= schedules.last;
    chosenPhase ??= _phaseFor(chosen, nowMinutes);

    return _OverviewEntry(
      row: row,
      course: course,
      phase: chosenPhase,
      hasSchedule: true,
      endTimeLabel: _formatTime12h(chosen.endTime),
      room: chosen.room.trim().isEmpty ? null : chosen.room.trim(),
    );
  }

  static _ClassPhase _phaseFor(ScheduleItem schedule, int nowMinutes) {
    final startMin = _parseMinutes(schedule.startTime);
    final endMin = _parseMinutes(schedule.endTime);
    if (startMin == null || endMin == null || endMin <= startMin) {
      return _ClassPhase.finished;
    }
    if (nowMinutes >= startMin && nowMinutes < endMin) {
      return _ClassPhase.current;
    }
    if (nowMinutes < startMin) {
      return _ClassPhase.upcoming;
    }
    return _ClassPhase.finished;
  }

  static int? _parseMinutes(String raw) {
    final trimmed = raw.trim();
    final m24 = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(trimmed);
    if (m24 != null) {
      final h = int.parse(m24[1]!);
      final min = int.parse(m24[2]!);
      return (h < 24 && min < 60) ? h * 60 + min : null;
    }
    final m12 = RegExp(r'^(\d{1,2}):(\d{2})\s*([AaPp][Mm])$')
        .firstMatch(trimmed);
    if (m12 != null) {
      var h = int.parse(m12[1]!);
      final min = int.parse(m12[2]!);
      if (h < 1 || h > 12 || min >= 60) return null;
      final isPm = m12[3]!.toUpperCase() == 'PM';
      h = (h % 12) + (isPm ? 12 : 0);
      return h * 60 + min;
    }
    return null;
  }

  static String? _formatTime12h(String raw) {
    final mins = _parseMinutes(raw);
    if (mins == null) return null;
    final hour24 = mins ~/ 60;
    final min = (mins % 60).toString().padLeft(2, '0');
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    return '$hour12:$min $period';
  }
}

class _TodayOverviewDeck extends StatefulWidget {
  const _TodayOverviewDeck({
    required this.entries,
    required this.onOpenCourse,
    required this.onScanCourse,
  });

  final List<_OverviewEntry> entries;
  final Future<void> Function(Course course) onOpenCourse;
  final Future<void> Function(Course course) onScanCourse;

  @override
  State<_TodayOverviewDeck> createState() => _TodayOverviewDeckState();
}

class _TodayOverviewDeckState extends State<_TodayOverviewDeck> {
  int? _focusedIndex;
  int? _lastAutoFocusIndex;

  @override
  void initState() {
    super.initState();
    _lastAutoFocusIndex = _defaultFocusIndex(widget.entries);
    _focusedIndex = _lastAutoFocusIndex;
  }

  @override
  void didUpdateWidget(covariant _TodayOverviewDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entries.isEmpty) {
      _focusedIndex = null;
      _lastAutoFocusIndex = null;
      return;
    }
    final oldIds = [for (final e in oldWidget.entries) e.row.courseId];
    final newIds = [for (final e in widget.entries) e.row.courseId];
    final listChanged =
        oldIds.length != newIds.length ||
        [for (var i = 0; i < oldIds.length; i++) oldIds[i] == newIds[i]]
            .contains(false);
    final autoFocus = _defaultFocusIndex(widget.entries);
    final timePhaseChanged = autoFocus != _lastAutoFocusIndex;

    if (listChanged || timePhaseChanged) {
      _lastAutoFocusIndex = autoFocus;
      _focusedIndex = autoFocus;
    } else if (_focusedIndex != null &&
        _focusedIndex! >= widget.entries.length) {
      _focusedIndex = widget.entries.length - 1;
    }
  }

  static int? _defaultFocusIndex(List<_OverviewEntry> entries) {
    if (entries.isEmpty) return null;
    final live = entries.indexWhere((e) => e.phase == _ClassPhase.current);
    if (live != -1) return live;
    final next = entries.indexWhere((e) => e.phase == _ClassPhase.upcoming);
    if (next != -1) return next;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('today_overview_deck'),
      children: [
        for (var i = 0; i < widget.entries.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: i == _focusedIndex || widget.entries.length == 1
                ? _FocusedOverviewCard(
                    entry: widget.entries[i],
                    onOpenCourse: widget.entries[i].course != null
                        ? () => widget.onOpenCourse(widget.entries[i].course!)
                        : null,
                    onScanCourse: widget.entries[i].course != null
                        ? () => widget.onScanCourse(widget.entries[i].course!)
                        : null,
                  )
                : _CompactOverviewCard(
                    entry: widget.entries[i],
                    onTap: () => setState(() => _focusedIndex = i),
                  ),
          ),
        ],
      ],
    );
  }
}

class _FocusedOverviewCard extends StatelessWidget {
  const _FocusedOverviewCard({
    required this.entry,
    this.onOpenCourse,
    this.onScanCourse,
  });

  final _OverviewEntry entry;
  final VoidCallback? onOpenCourse;
  final VoidCallback? onScanCourse;

  static const _creamInk = Color(0xFF181818);
  static const _creamMutedInk = Color(0xFF4A463B);

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const radius = BorderRadius.all(Radius.circular(22));

    final isLive = entry.phase == _ClassPhase.current;
    final isUpcoming = entry.phase == _ClassPhase.upcoming;
    final isFinished = entry.phase == _ClassPhase.finished;

    final String phaseLabel;
    if (isLive) {
      phaseLabel = 'Now';
    } else if (isUpcoming) {
      phaseLabel = 'Up Next';
    } else {
      phaseLabel = entry.hasSchedule ? 'Ended' : 'Recorded';
    }

    final timeRange = entry.endTimeLabel != null
        ? '${entry.row.startTimeLabel} - ${entry.endTimeLabel}'
        : entry.row.startTimeLabel;

    final primaryInk = isLive ? _creamInk : tt.textPrimary;
    final secondaryInk = isLive ? _creamMutedInk : tt.textSecondary;

    final cardDecoration = isLive
        ? BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [Color(0xFFFAF6E6), Color(0xFFECE4C8)]
                  : const [Color(0xFFF6F0D8), Color(0xFFE9DFBC)],
            ),
          )
        : BoxDecoration(
            color: isDark ? tt.surfaceElevated : tt.surface,
            borderRadius: radius,
          );

    return Container(
      decoration: cardDecoration,
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onOpenCourse,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Text(
                      phaseLabel,
                      style: TextStyle(
                        color: isLive ? primaryInk : secondaryInk,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        timeRange,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: secondaryInk,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    if (entry.room != null) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          entry.room!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: secondaryInk,
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    if (onOpenCourse != null) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: secondaryInk,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: primaryInk,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.35,
                  ),
                ),
                if (isFinished || entry.totalChecked > 0) ...[
                  const SizedBox(height: 8),
                  _AttendanceCountsStrip(
                    row: entry.row,
                    primaryInk: primaryInk,
                    secondaryInk: secondaryInk,
                  ),
                ],
                if (!isFinished && onScanCourse != null) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: FilledButton.icon(
                      key: Key('overview_scan_${entry.row.courseId}'),
                      onPressed: onScanCourse,
                      style: FilledButton.styleFrom(
                        backgroundColor: isLive
                            ? _creamInk
                            : tt.primaryActionBg,
                        foregroundColor: isLive
                            ? const Color(0xFFFDFEED)
                            : tt.primaryActionFg,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.contactless_rounded, size: 19),
                      label: const Text(
                        'Start Scan',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactOverviewCard extends StatelessWidget {
  const _CompactOverviewCard({required this.entry, required this.onTap});

  final _OverviewEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? tt.surfaceElevated : tt.surface,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tt.textPrimary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                entry.row.startTimeLabel,
                style: TextStyle(
                  color: tt.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: tt.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttendanceCountsStrip extends StatelessWidget {
  const _AttendanceCountsStrip({
    required this.row,
    required this.primaryInk,
    required this.secondaryInk,
  });

  final CourseOverviewRow row;
  final Color primaryInk;
  final Color secondaryInk;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _metric(row.presentCount, 'Present'),
        const SizedBox(width: 16),
        _metric(row.lateCount, 'Late'),
        const SizedBox(width: 16),
        _metric(row.absentCount, 'Absent'),
      ],
    );
  }

  Widget _metric(int count, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          style: TextStyle(
            color: primaryInk,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: secondaryInk,
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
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
  final _titleCtrl = TextEditingController();
  late FolderColorToken _selectedColor;
  bool _saving = false;
  String? _error;

  Future<void> _create() async {
    if (_saving) return;
    if (_codeCtrl.text.trim().isEmpty || _titleCtrl.text.trim().isEmpty) {
      setState(() => _error = 'Enter the course code and title.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.repository.createCourse(
        professorId: widget.professorId,
        code: _codeCtrl.text,
        section: '',
        title: _titleCtrl.text,
        colorToken: _selectedColor,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on StateError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedColor = FolderColorToken
        .values[widget.initialColorIndex % FolderColorToken.values.length];
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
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
              'New course folder',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _codeCtrl,
              decoration: const InputDecoration(
                hintText: 'Course code (e.g. CS 3103)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(hintText: 'Course title'),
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
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: tt.absent, fontSize: 12.5)),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                onPressed: _saving ? null : _create,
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
