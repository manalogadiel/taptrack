import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/ui/screens/course_folder_screen.dart';
import 'package:taptrack/ui/widgets/profile_avatar.dart';
import 'package:taptrack/ui/widgets/sculpted_folder.dart';
import 'package:taptrack/ui/widgets/taptrack_logo.dart';

/// Home dashboard featuring Today's Overview smart focus deck and clean tonal
/// course cards.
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
  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  final _searchCtrl = TextEditingController();
  Timer? _clockTimer;
  String _query = '';
  bool _loading = true;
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
    final now = (widget.todayClock ?? DateTime.now)();
    final dateLabel =
        '${_weekdays[now.weekday - 1]}, ${_months[now.month - 1]} ${now.day}';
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

    final courseById = {for (final f in _folders) f.course.id: f.course};
    final nowMinutes = now.hour * 60 + now.minute;
    final schedulesByCourse = <String, List<ScheduleItem>>{};
    for (final sch in _todaySchedules) {
      schedulesByCourse.putIfAbsent(sch.courseId, () => []).add(sch);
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
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 116),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          TapTrackLogo(
                            color: tt.accent,
                            size: 26,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            'TapTrack',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateLabel,
                        style: TextStyle(
                          color: tt.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                ProfileAvatar(
                  name: widget.professor.name,
                  photo: widget.profilePhoto,
                  size: 44,
                ),
              ],
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  "Today's Overview",
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  overviewEntries.length == 1
                      ? '1 class'
                      : '${overviewEntries.length} classes',
                  style: TextStyle(
                    color: tt.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (overviewEntries.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: tt.surface,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: tt.cardShadow(isDark: isDark),
                ),
                child: Text(
                  'No classes scheduled today. Pick a course below or tap Scan to start attendance.',
                  style: TextStyle(
                    color: tt.textSecondary,
                    fontSize: 13.5,
                    height: 1.4,
                  ),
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
            const SizedBox(height: 26),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  'Course Folders',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  '${_folders.length} active',
                  style: TextStyle(
                    color: tt.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 44,
              decoration: BoxDecoration(
                color: tt.surface,
                borderRadius: BorderRadius.circular(16),
                boxShadow: isDark ? null : tt.cardShadow(isDark: false),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(Icons.search_rounded, color: tt.textMuted, size: 19),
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
            const SizedBox(height: 14),
            if (!_loading)
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context);
                  final minHeight = 104 + textScale.scale(34);
                  final tileHeight = ((constraints.maxWidth - 12) / 2 / 1.20)
                      .clamp(minHeight, minHeight + 44);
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
                        onTap: () => _openCourseFolder(summary.course),
                      );
                    },
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Clean borderless tonal stationery card for a course.
class _CourseFolderCard extends StatelessWidget {
  const _CourseFolderCard({required this.summary, required this.onTap});

  final CourseFolderSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final course = summary.course;
    final accent = course.colorToken.resolvedTint(isDark: isDark);
    const radius = BorderRadius.all(Radius.circular(20));

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: tt.cardShadow(isDark: isDark),
      ),
      child: TonalCardSurface(
        topColor: course.colorToken.surfaceTint(isDark: isDark),
        bottomColor: course.colorToken.surfaceTintBottom(isDark: isDark),
        borderRadius: radius,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            splashColor: accent.withValues(alpha: 0.14),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.displayLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.35,
                      color: tt.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    course.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.28,
                      fontWeight: FontWeight.w500,
                      color: tt.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${summary.pdfCount} PDFs',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: tt.textPrimary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const Spacer(),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: tt.textSecondary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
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
    const radius = BorderRadius.all(Radius.circular(20));

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: isDark ? tt.surface : tt.surfaceElevated,
        borderRadius: radius,
        boxShadow: isDark ? null : tt.cardShadow(isDark: false),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: const Key('home_add_course_tile'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DarkIconMedallion(
                  icon: Icons.add_rounded,
                  size: 32,
                  iconSize: 18,
                  backgroundColor: tt.accent.withValues(
                    alpha: isDark ? 0.22 : 0.14,
                  ),
                  iconColor: tt.accent,
                ),
                const Spacer(),
                Text(
                  'Add New',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFamily,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.35,
                    color: tt.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Course Folders',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: tt.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _ClassPhase { finished, current, upcoming }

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

  String get title =>
      row.section.isEmpty ? row.courseCode : '${row.courseCode}  ${row.section}';

  int get totalChecked =>
      row.presentCount + row.lateCount + row.absentCount;

  factory _OverviewEntry.from({
    required CourseOverviewRow row,
    required Course? course,
    required List<ScheduleItem> schedules,
    required int nowMinutes,
  }) {
    if (schedules.isEmpty) {
      // Ad-hoc session recorded today without a scheduled class window —
      // never highlight as live NOW.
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
    final m12 = RegExp(
      r'^(\d{1,2}):(\d{2})\s*([AaPp][Mm])$',
    ).firstMatch(trimmed);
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

/// Vertically bounded focus list for Today's Overview.
/// Automatically expands the active (or next upcoming) class based on time,
/// keeps all classes calm and un-highlighted once the day's schedule has
/// passed, and lets the professor tap any class to expand it.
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
  static const _maxDeckHeight = 296.0;
  static const _compactStride = 60.0;

  final _scrollController = ScrollController();
  int? _focusedIndex;
  int? _lastAutoFocusIndex;

  @override
  void initState() {
    super.initState();
    _lastAutoFocusIndex = _defaultFocusIndex(widget.entries);
    _focusedIndex = _lastAutoFocusIndex;
    if ((_focusedIndex ?? 0) > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToFocused(animate: false);
      });
    }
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
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollToFocused(animate: !listChanged);
      });
    } else if (_focusedIndex != null &&
        _focusedIndex! >= widget.entries.length) {
      _focusedIndex = widget.entries.length - 1;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  static int? _defaultFocusIndex(List<_OverviewEntry> entries) {
    if (entries.isEmpty) return null;
    final live = entries.indexWhere((e) => e.phase == _ClassPhase.current);
    if (live != -1) return live;
    final next = entries.indexWhere((e) => e.phase == _ClassPhase.upcoming);
    if (next != -1) return next;
    // All classes for today have finished — don't auto-highlight any card.
    return null;
  }

  void _focusIndex(int index) {
    if (index < 0 || index >= widget.entries.length) return;
    if (_focusedIndex != index) {
      setState(() => _focusedIndex = index);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollToFocused(animate: true);
    });
  }

  Future<void> _scrollToFocused({required bool animate}) async {
    final focused = _focusedIndex;
    if (focused == null || !_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    if (maxScroll <= 0) return;
    final target = (focused * _compactStride).clamp(0.0, maxScroll);
    if ((target - _scrollController.offset).abs() < 2) return;
    if (animate) {
      await _scrollController.animateTo(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scrollController.jumpTo(target);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.entries.length == 1) {
      final entry = widget.entries.first;
      return _FocusedOverviewCard(
        entry: entry,
        onOpenCourse: entry.course != null
            ? () => widget.onOpenCourse(entry.course!)
            : null,
        onScanCourse: entry.course != null
            ? () => widget.onScanCourse(entry.course!)
            : null,
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: _maxDeckHeight),
      child: ListView.separated(
        key: const Key('today_overview_deck'),
        controller: _scrollController,
        shrinkWrap: true,
        primary: false,
        physics: const ClampingScrollPhysics(),
        itemCount: widget.entries.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final entry = widget.entries[index];
          final isFocused = index == _focusedIndex;
          return AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: isFocused
                ? _FocusedOverviewCard(
                    entry: entry,
                    onOpenCourse: entry.course != null
                        ? () => widget.onOpenCourse(entry.course!)
                        : null,
                    onScanCourse: entry.course != null
                        ? () => widget.onScanCourse(entry.course!)
                        : null,
                  )
                : _CompactOverviewCard(
                    entry: entry,
                    onTap: () => _focusIndex(index),
                  ),
          );
        },
      ),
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

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const radius = BorderRadius.all(Radius.circular(20));

    final isLive = entry.phase == _ClassPhase.current;
    final isUpcoming = entry.phase == _ClassPhase.upcoming;
    final isFinished = entry.phase == _ClassPhase.finished;

    final String phaseLabel;
    final Color phaseBg;
    final Color phaseFg;
    if (isLive) {
      phaseLabel = 'NOW';
      phaseBg = tt.accent;
      phaseFg = Colors.white;
    } else if (isUpcoming) {
      phaseLabel = 'UP NEXT';
      phaseBg = tt.accent.withValues(alpha: isDark ? 0.18 : 0.11);
      phaseFg = tt.accent;
    } else {
      phaseLabel = entry.hasSchedule ? 'ENDED' : 'RECORDED';
      phaseBg = isDark
          ? Colors.white.withValues(alpha: 0.08)
          : Colors.black.withValues(alpha: 0.06);
      phaseFg = tt.textSecondary;
    }

    final cardContent = Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onOpenCourse,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: phaseBg,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Text(
                      phaseLabel,
                      style: TextStyle(
                        fontFamily: AppTheme.displayFamily,
                        color: phaseFg,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Text(
                    entry.row.startTimeLabel,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      color: isLive ? tt.textPrimary : tt.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (entry.endTimeLabel != null)
                    Flexible(
                      child: Text(
                        ' – ${entry.endTimeLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: tt.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  if (onOpenCourse != null) ...[
                    const SizedBox(width: 6),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: tt.textMuted,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                entry.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: AppTheme.displayFamily,
                  color: tt.textPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  height: 1.15,
                ),
              ),
              if (isFinished) ...[
                const SizedBox(height: 12),
                _AttendanceCountsStrip(
                  row: entry.row,
                  emphasized: true,
                ),
              ] else ...[
                if (entry.totalChecked > 0) ...[
                  const SizedBox(height: 6),
                  _AttendanceCountsStrip(
                    row: entry.row,
                    emphasized: false,
                  ),
                ],
                const SizedBox(height: 12),
                if (onScanCourse != null)
                  SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: Material(
                      color: isLive
                          ? tt.accent
                          : tt.accent.withValues(alpha: isDark ? 0.20 : 0.12),
                      borderRadius: BorderRadius.circular(13),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: Key('overview_scan_${entry.row.courseId}'),
                        onTap: onScanCourse,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            TapTrackLogo(
                              size: 18,
                              color: isLive ? Colors.white : tt.accent,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              'Start Scan',
                              style: TextStyle(
                                fontFamily: AppTheme.displayFamily,
                                color: isLive ? Colors.white : tt.accent,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: tt.cardShadow(isDark: isDark),
      ),
      child: isLive
          ? TonalCardSurface(
              topColor: tt.neutralBloom(isDark: isDark),
              bottomColor: tt.neutralMutedBase(isDark: isDark),
              borderRadius: radius,
              child: cardContent,
            )
          : ColoredBox(
              color: isUpcoming
                  ? (isDark ? tt.surfaceElevated : tt.surface)
                  : tt.surface,
              child: cardContent,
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
    const radius = BorderRadius.all(Radius.circular(16));
    final isLive = entry.phase == _ClassPhase.current;
    final isFinished = entry.phase == _ClassPhase.finished;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: tt.surface,
        borderRadius: radius,
        boxShadow: isDark ? null : tt.cardShadow(isDark: false),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
            child: Row(
              children: [
                if (isLive) ...[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: tt.accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 9),
                ],
                Expanded(
                  child: Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      color: isFinished ? tt.textSecondary : tt.textPrimary,
                      fontSize: 14.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.25,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  entry.row.startTimeLabel,
                  style: TextStyle(
                    fontFamily: AppTheme.displayFamily,
                    color: isLive ? tt.accent : tt.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (isFinished) ...[
                  const SizedBox(width: 6),
                  Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: tt.textMuted,
                  ),
                ],
                const SizedBox(width: 4),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 17,
                  color: tt.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AttendanceCountsStrip extends StatelessWidget {
  const _AttendanceCountsStrip({required this.row, required this.emphasized});

  final CourseOverviewRow row;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Wrap(
      spacing: emphasized ? 16 : 12,
      runSpacing: 4,
      children: [
        _metric(
          tt,
          tone: tt.present,
          label: 'Present',
          count: row.presentCount,
          emphasized: emphasized,
        ),
        _metric(
          tt,
          tone: tt.late,
          label: 'Late',
          count: row.lateCount,
          emphasized: emphasized,
        ),
        _metric(
          tt,
          tone: tt.absent,
          label: 'Absent',
          count: row.absentCount,
          emphasized: emphasized,
        ),
      ],
    );
  }

  static Widget _metric(
    TapTrackColors tt, {
    required Color tone,
    required String label,
    required int count,
    required bool emphasized,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          style: TextStyle(
            fontFamily: AppTheme.displayFamily,
            color: count > 0 ? tone : tt.textMuted,
            fontSize: emphasized ? 16 : 13,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            color: count > 0 ? tt.textSecondary : tt.textMuted,
            fontSize: emphasized ? 12.5 : 11.5,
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
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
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
            const SizedBox(height: 16),
            Row(
              children: [
                Text('FOLDER COLOR', style: AppTheme.eyebrow(tt)),
                const SizedBox(width: 14),
                for (final token in FolderColorToken.values)
                  GestureDetector(
                    onTap: () => setState(() => _selectedColor = token),
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            token.vibrantGradientFor(isDark: isDark).$1,
                            token.vibrantGradientFor(isDark: isDark).$2,
                          ],
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: _selectedColor == token
                          ? const Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: TapTrackColors.inkOnVibrant,
                            )
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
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
