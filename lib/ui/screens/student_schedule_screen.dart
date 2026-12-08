import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/ui/widgets/schedule_week_grid.dart';
import 'package:taptrack/ui/widgets/sliding_selector.dart';

class StudentScheduleScreen extends StatefulWidget {
  const StudentScheduleScreen({
    super.key,
    required this.schedule,
    required this.idRegistered,
  });

  final ValueListenable<List<ScheduleItem>> schedule;
  final bool idRegistered;

  @override
  State<StudentScheduleScreen> createState() => _StudentScheduleScreenState();
}

class _StudentScheduleScreenState extends State<StudentScheduleScreen> {
  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  bool _showWeek = false;

  String _time(BuildContext context, String value) {
    final parts = value.split(':');
    final time = TimeOfDay(
      hour: int.parse(parts[0]),
      minute: int.parse(parts[1]),
    );
    return time.format(context);
  }

  @override
  Widget build(BuildContext context) {
    final tt = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: widget.schedule,
          builder: (context, items, _) {
            final byDay = <int, List<ScheduleItem>>{};
            for (final item in items) {
              (byDay[item.dayOfWeek] ??= []).add(item);
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 112),
              children: [
                Text(
                  'Schedule',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 2),
                Text(
                  _showWeek ? 'Weekly Timetable' : 'My Classes',
                  style: TextStyle(color: tt.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 14),
                if (items.isNotEmpty) ...[
                  Center(
                    child: SizedBox(
                      width: 228,
                      child: SlidingSelector(
                        labels: const ['List', 'Week'],
                        index: _showWeek ? 1 : 0,
                        onSelect: (index) =>
                            setState(() => _showWeek = index == 1),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                ],
                if (items.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: isDark ? tt.surfaceElevated : tt.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: tt.borderSubtle),
                    ),
                    child: Text(
                      widget.idRegistered
                          ? 'Classes appear here after your professor adds you and both phones sync.'
                          : 'Register your school ID to receive your classes.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: tt.textSecondary, fontSize: 13.5),
                    ),
                  )
                else if (_showWeek)
                  ScheduleWeekGrid(
                    items: items,
                    today: DateTime.now().weekday,
                    onSelect: (_) {},
                  )
                else
                  for (final day in byDay.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 10, 2, 10),
                      child: Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: tt.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _weekdays[day.key - 1],
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                    ),
                    for (final item in day.value)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: isDark ? tt.surfaceElevated : tt.surface,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(color: tt.borderSubtle),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                [item.courseCode, item.courseSection]
                                    .whereType<String>()
                                    .where((part) => part.isNotEmpty)
                                    .join(' • '),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              if (item.courseTitle case final String title
                                  when title.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  title,
                                  style: TextStyle(
                                    color: tt.textSecondary,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Text(
                                [
                                  '${_time(context, item.startTime)} – ${_time(context, item.endTime)}',
                                  if (item.room.isNotEmpty) item.room,
                                ].join('  •  '),
                                style: TextStyle(
                                  color: tt.textSecondary,
                                  fontSize: 12,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}
