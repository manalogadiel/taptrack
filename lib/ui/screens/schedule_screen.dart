import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/schedule/schediel_import_parser.dart';
import 'package:taptrack/ui/widgets/schedule_week_grid.dart';
import 'package:taptrack/ui/widgets/sculpted_folder.dart';
import 'package:taptrack/ui/widgets/sliding_selector.dart';
import 'package:taptrack/ui/widgets/taptrack_logo.dart';

/// Weekly timetable view ("Mini-Schediel") with dashed-ring day selector
/// and a vibrant featured Next Class card.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({
    super.key,
    required this.repository,
    required this.professor,
    required this.onStartAttendance,
    this.onScheduleChanged,
    this.clock,
  });

  final TapTrackRepository repository;
  final Professor professor;
  final Future<void> Function(Course course) onStartAttendance;
  final VoidCallback? onScheduleChanged;
  final DateTime Function()? clock;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _dayFullNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  late int _selectedDay;
  bool _loading = true;
  bool _showWeek = false;
  List<ScheduleItem> _weekItems = const [];
  List<ScheduleItem> get _dayItems =>
      _weekItems.where((item) => item.dayOfWeek == _selectedDay).toList();
  List<Course> _courses = const [];

  @override
  void initState() {
    super.initState();
    _selectedDay = (widget.clock ?? DateTime.now)().weekday;
    _loadDay();
  }

  Future<void> _loadDay() async {
    final items = await widget.repository.listAllSchedules(widget.professor.id);
    final courses = await widget.repository.listCoursesByProfessor(
      widget.professor.id,
    );
    if (!mounted) return;
    setState(() {
      _weekItems = items;
      _courses = courses;
      _loading = false;
    });
  }

  Future<void> _launchForSchedule(ScheduleItem item) async {
    final course = await widget.repository.findCourseById(item.courseId);
    if (course == null || !mounted) return;
    await widget.onStartAttendance(course);
    await _loadDay();
  }

  Future<void> _openImportSheet() async {
    final result = await showModalBottomSheet<({int imported, int skipped})>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ImportSchedielSheet(
        repository: widget.repository,
        professorId: widget.professor.id,
      ),
    );

    if (result != null && result.imported > 0) {
      await _loadDay();
      widget.onScheduleChanged?.call();
      if (mounted && result.skipped > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported classes (${result.skipped} entries skipped).',
            ),
          ),
        );
      }
    }
  }

  Future<void> _openManualAddSheet() async {
    if (_courses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a course folder from Home first.')),
      );
      return;
    }

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _AddScheduleSlotSheet(
        repository: widget.repository,
        courses: _courses,
        selectedDay: _selectedDay,
        dayName: _dayFullNames[_selectedDay - 1],
      ),
    );

    if (added == true) {
      await _loadDay();
      widget.onScheduleChanged?.call();
    }
  }

  int? _parseMinutes(String raw) {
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

  ({int index, String? badge}) _pickFeatured(
    List<ScheduleItem> items,
    DateTime now,
  ) {
    if (items.isEmpty) return (index: 0, badge: null);
    if (_selectedDay != now.weekday) return (index: 0, badge: null);
    final nowMins = now.hour * 60 + now.minute;
    for (var i = 0; i < items.length; i++) {
      final start = _parseMinutes(items[i].startTime);
      final end = _parseMinutes(items[i].endTime);
      if (start == null || end == null || end <= start) continue;
      if (nowMins >= start && nowMins < end) {
        return (index: i, badge: 'NOW');
      }
      if (start > nowMins) {
        return (index: i, badge: 'UP NEXT');
      }
    }
    return (index: 0, badge: null);
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final now = (widget.clock ?? DateTime.now)();
    final dayItems = _dayItems;
    final courseById = {for (final c in _courses) c.id: c};
    final scheduledDays = _weekItems.map((e) => e.dayOfWeek).toSet();
    final featured = _pickFeatured(dayItems, now);
    final featuredItem = dayItems.isEmpty ? null : dayItems[featured.index];
    final otherItems = [
      for (var i = 0; i < dayItems.length; i++)
        if (i != featured.index) dayItems[i],
    ];

    return SafeArea(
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
                    Text(
                      'Schedule',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _showWeek
                          ? 'Weekly timetable'
                          : _dayFullNames[_selectedDay - 1],
                      style: TextStyle(
                        color: tt.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              _HeaderActionButton(
                key: const Key('schediel_import_btn'),
                label: '+ Import',
                onTap: _openImportSheet,
              ),
              const SizedBox(width: 8),
              _HeaderActionButton(
                key: const Key('add_schedule_btn'),
                label: '+ Add',
                onTap: _openManualAddSheet,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: SizedBox(
              width: 224,
              child: SlidingSelector(
                labels: const ['Today', 'Week'],
                index: _showWeek ? 1 : 0,
                height: 38,
                onSelect: (index) => setState(() {
                  _showWeek = index == 1;
                  if (!_showWeek) {
                    _selectedDay = (widget.clock ?? DateTime.now)().weekday;
                  }
                }),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (!_showWeek)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(7, (idx) {
                final day = idx + 1;
                final selected = _selectedDay == day;
                final hasClass = scheduledDays.contains(day);
                return GestureDetector(
                  onTap: () => setState(() => _selectedDay = day),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: selected ? tt.accent : Colors.transparent,
                        ),
                        child: Text(
                          _dayLabels[idx],
                          style: TextStyle(
                            fontFamily: selected
                                ? AppTheme.displayFamily
                                : AppTheme.fontFamily,
                            fontSize: 14,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: selected
                                ? Colors.white
                                : hasClass
                                ? tt.textPrimary
                                : tt.textMuted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 4.5,
                        height: 4.5,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: hasClass && !selected
                              ? tt.accent
                              : Colors.transparent,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          const SizedBox(height: 18),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_showWeek)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: tt.surface,
                borderRadius: BorderRadius.circular(22),
                boxShadow: tt.cardShadow(isDark: isDark),
              ),
              child: ScheduleWeekGrid(
                items: _weekItems,
                today: now.weekday,
                courseColors: {for (final c in _courses) c.id: c.colorToken},
                now: now,
                onSelect: _launchForSchedule,
              ),
            )
          else if (featuredItem == null)
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: tt.surface,
                borderRadius: BorderRadius.circular(22),
                boxShadow: tt.cardShadow(isDark: isDark),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No classes on this day',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap + Import to load from Schediel or + Add to schedule a class slot.',
                    style: TextStyle(
                      color: tt.textSecondary,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            _FeaturedClassCard(
              item: featuredItem,
              colorToken:
                  courseById[featuredItem.courseId]?.colorToken ??
                  FolderColorToken.cobalt,
              statusBadge: featured.badge,
              onStartTap: () => _launchForSchedule(featuredItem),
            ),
            if (otherItems.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text('OTHER CLASSES', style: AppTheme.eyebrow(tt)),
              const SizedBox(height: 10),
              Container(
                decoration: BoxDecoration(
                  color: tt.surface,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: tt.cardShadow(isDark: isDark),
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      for (var i = 0; i < otherItems.length; i++) ...[
                        if (i > 0)
                          Divider(
                            height: 1,
                            thickness: 0.6,
                            indent: 20,
                            endIndent: 20,
                            color: tt.hairline,
                          ),
                        _ScheduleSlotRow(
                          item: otherItems[i],
                          tone:
                              courseById[otherItems[i].courseId]?.colorToken
                                  .resolvedTint(isDark: isDark) ??
                              tt.textSecondary,
                          onTap: () => _launchForSchedule(otherItems[i]),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _HeaderActionButton extends StatelessWidget {
  const _HeaderActionButton({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Material(
      color: tt.surfaceElevated,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          child: Text(
            label,
            style: TextStyle(
              color: tt.textPrimary,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// Crisp tonal card spotlighting the active or next scheduled class.
class _FeaturedClassCard extends StatelessWidget {
  const _FeaturedClassCard({
    required this.item,
    required this.colorToken,
    required this.onStartTap,
    this.statusBadge,
  });

  final ScheduleItem item;
  final FolderColorToken colorToken;
  final VoidCallback onStartTap;
  final String? statusBadge;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = colorToken.resolvedTint(isDark: isDark);
    final header =
        '${item.courseCode ?? 'Course'} • ${item.courseSection ?? ''}';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: tt.cardShadow(isDark: isDark),
      ),
      child: TonalCardSurface(
        topColor: colorToken.surfaceTint(isDark: isDark),
        bottomColor: colorToken.surfaceTintBottom(isDark: isDark),
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (statusBadge != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        statusBadge!,
                        style: const TextStyle(
                          fontFamily: AppTheme.displayFamily,
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : Colors.black.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${item.startTime} – ${item.endTime}',
                      style: TextStyle(
                        color: tt.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                header,
                style: TextStyle(
                  fontFamily: AppTheme.displayFamily,
                  color: tt.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  height: 1.12,
                ),
              ),
              if (item.courseTitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  item.courseTitle!,
                  style: TextStyle(
                    color: tt.textSecondary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Text(
                item.room,
                style: TextStyle(
                  color: tt.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  key: const Key('schedule_start_attendance_btn'),
                  onPressed: onStartTap,
                  style: FilledButton.styleFrom(
                    backgroundColor: tt.primaryActionBg,
                    foregroundColor: tt.primaryActionFg,
                  ),
                  icon: TapTrackLogo(color: tt.primaryActionFg, size: 20),
                  label: const Text('Start Attendance'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScheduleSlotRow extends StatelessWidget {
  const _ScheduleSlotRow({
    required this.item,
    required this.tone,
    required this.onTap,
  });

  final ScheduleItem item;
  final Color tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.courseCode ?? ''} • ${item.courseSection ?? ''}',
                    style: TextStyle(
                      fontFamily: AppTheme.displayFamily,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: tt.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.startTime} – ${item.endTime}  ·  ${item.room}',
                    style: TextStyle(
                      color: tt.textSecondary,
                      fontSize: 12.5,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: tt.textMuted, size: 20),
          ],
        ),
      ),
    );
  }
}

class _ImportSchedielSheet extends StatefulWidget {
  const _ImportSchedielSheet({
    required this.repository,
    required this.professorId,
  });

  final TapTrackRepository repository;
  final String professorId;

  @override
  State<_ImportSchedielSheet> createState() => _ImportSchedielSheetState();
}

class _ImportSchedielSheetState extends State<_ImportSchedielSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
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
              'Import from Schediel',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              'Paste a Schediel JSON export or schediel:// offline share link.',
              style: TextStyle(color: tt.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('schediel_import_input'),
              controller: _ctrl,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: '[{"courseCode":"CS 3103",...}] or schediel://...',
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                key: const Key('schediel_import_submit'),
                onPressed: () async {
                  final parsed = SchedielImportParser.parse(_ctrl.text);
                  if (parsed.items.isEmpty) {
                    if (context.mounted) {
                      Navigator.of(context).pop(
                        (imported: 0, skipped: parsed.skippedCount),
                      );
                    }
                    return;
                  }
                  final count = await widget.repository.importSchedielItems(
                    widget.professorId,
                    parsed.items,
                  );
                  if (context.mounted) {
                    Navigator.of(context).pop(
                      (imported: count, skipped: parsed.skippedCount),
                    );
                  }
                },
                child: const Text('Import Classes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddScheduleSlotSheet extends StatefulWidget {
  const _AddScheduleSlotSheet({
    required this.repository,
    required this.courses,
    required this.selectedDay,
    required this.dayName,
  });

  final TapTrackRepository repository;
  final List<Course> courses;
  final int selectedDay;
  final String dayName;

  @override
  State<_AddScheduleSlotSheet> createState() => _AddScheduleSlotSheetState();
}

class _AddScheduleSlotSheetState extends State<_AddScheduleSlotSheet> {
  late Course _selectedCourse;
  final _startCtrl = TextEditingController(text: '08:30');
  final _endCtrl = TextEditingController(text: '10:00');
  final _roomCtrl = TextEditingController(text: 'CICS Lab 304');

  @override
  void initState() {
    super.initState();
    _selectedCourse = widget.courses.first;
  }

  @override
  void dispose() {
    _startCtrl.dispose();
    _endCtrl.dispose();
    _roomCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
              'Add Class on ${widget.dayName}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<Course>(
              initialValue: _selectedCourse,
              items: [
                for (final c in widget.courses)
                  DropdownMenuItem(value: c, child: Text(c.displayLabel)),
              ],
              onChanged: (c) {
                if (c != null) setState(() => _selectedCourse = c);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _startCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Start (08:30)',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _endCtrl,
                    decoration: const InputDecoration(hintText: 'End (10:00)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _roomCtrl,
              decoration: const InputDecoration(hintText: 'Room / Lab'),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                onPressed: () async {
                  await widget.repository.addSchedule(
                    courseId: _selectedCourse.id,
                    dayOfWeek: widget.selectedDay,
                    startTime: _startCtrl.text.trim(),
                    endTime: _endCtrl.text.trim(),
                    room: _roomCtrl.text.trim().isEmpty
                        ? 'TBA'
                        : _roomCtrl.text.trim(),
                  );
                  if (context.mounted) Navigator.of(context).pop(true);
                },
                child: const Text('Save Slot'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
