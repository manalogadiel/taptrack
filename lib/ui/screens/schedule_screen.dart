import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/services/schedule/schediel_import_parser.dart';
import 'package:taptrack/ui/widgets/schedule_week_grid.dart';
import 'package:taptrack/ui/widgets/sliding_selector.dart';

/// Weekly timetable view ("Mini-Schediel") with offline Schediel import.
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

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final dayItems = _dayItems;
    final courseById = {for (final c in _courses) c.id: c};

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 112),
        children: [
          Row(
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
                          ? 'Weekly Schedule'
                          : _dayFullNames[_selectedDay - 1],
                      style: TextStyle(color: tt.textSecondary, fontSize: 13),
                    ),
                  ],
                ),
              ),
              _HeaderActionChip(
                key: const Key('schediel_import_btn'),
                label: '+ Import',
                onTap: _openImportSheet,
              ),
              const SizedBox(width: 8),
              _HeaderActionChip(
                key: const Key('add_schedule_btn'),
                label: '+ Add',
                onTap: _openManualAddSheet,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Center(
            child: SizedBox(
              width: 228,
              child: SlidingSelector(
                labels: const ['Today', 'Week'],
                index: _showWeek ? 1 : 0,
                indicatorColor: FolderColorStyle.periwinkle,
                selectedForeground: TapTrackColors.dark.canvas,
                onSelect: (index) => setState(() {
                  _showWeek = index == 1;
                  if (!_showWeek) {
                    _selectedDay = (widget.clock ?? DateTime.now)().weekday;
                  }
                }),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (!_showWeek)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: List.generate(7, (idx) {
                  final day = idx + 1;
                  final selected = _selectedDay == day;
                  final isWeekend = day >= 6;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        setState(() => _selectedDay = day);
                      },
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: selected
                                ? TapTrackColors.nfcBlue
                                : Colors.transparent,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _dayLabels[idx],
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: selected
                                  ? Colors.white
                                  : isWeekend
                                  ? tt.textMuted
                                  : tt.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          const SizedBox(height: 20),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_showWeek)
            ScheduleWeekGrid(
              items: _weekItems,
              today: (widget.clock ?? DateTime.now)().weekday,
              onSelect: _launchForSchedule,
            )
          else if (dayItems.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: tt.surfaceElevated,
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'No classes on this day',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap + Import to load from Schediel or + Add to schedule a class slot.',
                    style: TextStyle(color: tt.textSecondary, fontSize: 13),
                  ),
                ],
              ),
            )
          else ...[
            _NextClassCard(
              item: dayItems.first,
              onStartTap: () => _launchForSchedule(dayItems.first),
            ),
            const SizedBox(height: 16),
            if (dayItems.length > 1) ...[
              Text(
                'Other Classes',
                style: TextStyle(
                  color: tt.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 10),
              for (final item in dayItems.skip(1))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _ScheduleSlotTile(
                    item: item,
                    tint:
                        courseById[item.courseId]?.colorToken.tintColor ??
                        tt.accent,
                    onTap: () => _launchForSchedule(item),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _HeaderActionChip extends StatelessWidget {
  const _HeaderActionChip({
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
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
        ),
      ),
    );
  }
}

class _NextClassCard extends StatelessWidget {
  const _NextClassCard({required this.item, required this.onStartTap});

  final ScheduleItem item;
  final VoidCallback onStartTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final header = item.courseCode ?? 'Course';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF425C8F), Color(0xFF283A61), Color(0xFF1B2742)]
              : const [Color(0xFFD6E4FF), Color(0xFFEAF1FF), Color(0xFFF8FAFF)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Next',
            style: TextStyle(
              color: isDark
                  ? const Color(0xFFD3E1FF)
                  : const Color(0xFF314D86),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            header,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.45,
            ),
          ),
          if (item.courseTitle != null) ...[
            const SizedBox(height: 2),
            Text(
              item.courseTitle!,
              style: TextStyle(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.78)
                    : tt.textSecondary,
                fontSize: 13.5,
              ),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                '${item.startTime} - ${item.endTime}',
                style: TextStyle(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.78)
                      : tt.textSecondary,
                  fontSize: 13,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (item.room.trim().isNotEmpty) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.room,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.78)
                          : tt.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 18),
          GestureDetector(
            key: const Key('schedule_start_attendance_btn'),
            onTap: onStartTap,
            child: Container(
              height: 48,
              padding: const EdgeInsets.fromLTRB(18, 6, 8, 6),
              decoration: BoxDecoration(
                color: tt.primaryActionBg,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Start Attendance',
                      style: TextStyle(
                        color: tt.primaryActionFg,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: tt.accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleSlotTile extends StatelessWidget {
  const _ScheduleSlotTile({
    required this.item,
    required this.tint,
    required this.onTap,
  });

  final ScheduleItem item;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    return Material(
      color: tt.surfaceElevated,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: tint, shape: BoxShape.circle),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.courseCode ?? 'Course',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.room.trim().isEmpty
                          ? '${item.startTime} - ${item.endTime}'
                          : '${item.startTime} - ${item.endTime}   ${item.room}',
                      style: TextStyle(
                        color: tt.textSecondary,
                        fontSize: 12,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.play_arrow_rounded, color: tt.accentLight),
            ],
          ),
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
          20,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Import from Schediel',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Paste a Schediel JSON export or schediel:// offline share link.',
              style: TextStyle(color: tt.textSecondary, fontSize: 12.5),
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
              height: 48,
              child: FilledButton(
                key: const Key('schediel_import_submit'),
                onPressed: () async {
                  final parsed = SchedielImportParser.parse(_ctrl.text);
                  if (parsed.items.isEmpty) {
                    if (context.mounted) {
                      Navigator.of(context)
                          .pop((imported: 0, skipped: parsed.skippedCount));
                    }
                    return;
                  }
                  final count = await widget.repository.importSchedielItems(
                    widget.professorId,
                    parsed.items,
                  );
                  if (context.mounted) {
                    Navigator.of(context)
                        .pop((imported: count, skipped: parsed.skippedCount));
                  }
                },
                style: FilledButton.styleFrom(
                  backgroundColor: tt.primaryActionBg,
                  foregroundColor: tt.primaryActionFg,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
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
              'Add Class on ${widget.dayName}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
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
                style: FilledButton.styleFrom(
                  backgroundColor: tt.primaryActionBg,
                  foregroundColor: tt.primaryActionFg,
                ),
                child: const Text('Save Slot'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
