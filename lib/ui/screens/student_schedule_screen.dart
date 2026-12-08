import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';
import 'package:taptrack/ui/widgets/schedule_week_grid.dart';
import 'package:taptrack/ui/widgets/sculpted_folder.dart';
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
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 116),
              children: [
                Text(
                  'Schedule',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 16),
                if (items.isNotEmpty) ...[
                  Center(
                    child: SizedBox(
                      width: 224,
                      child: SlidingSelector(
                        labels: const ['List', 'Week'],
                        index: _showWeek ? 1 : 0,
                        height: 38,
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
                      color: tt.surface,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: tt.cardShadow(isDark: isDark),
                    ),
                    child: Text(
                      widget.idRegistered
                          ? 'Classes appear here after your professor adds you and both phones sync.'
                          : 'Register your school ID to receive your classes.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: tt.textSecondary,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                  )
                else if (_showWeek)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: tt.surface,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: tt.cardShadow(isDark: isDark),
                    ),
                    child: ScheduleWeekGrid(
                      items: items,
                      today: DateTime.now().weekday,
                      onSelect: (_) {},
                    ),
                  )
                else
                  for (final day in byDay.entries) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(2, 12, 2, 10),
                      child: Text(
                        _weekdays[day.key - 1],
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: tt.surface,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: tt.cardShadow(isDark: isDark),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = 0; i < day.value.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 1,
                                thickness: 0.6,
                                indent: 66,
                                endIndent: 18,
                                color: tt.hairline,
                              ),
                            _buildRow(context, tt, isDark, day.value[i], i),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildRow(
    BuildContext context,
    TapTrackColors tt,
    bool isDark,
    ScheduleItem item,
    int index,
  ) {
    final tone = FolderColorToken.values[index % FolderColorToken.values.length]
        .resolvedTint(isDark: isDark);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DarkIconMedallion(
            icon: Icons.schedule_rounded,
            size: 38,
            iconSize: 18,
            backgroundColor: isDark ? tt.canvas : tt.surfaceElevated,
            iconColor: tone,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [item.courseCode, item.courseSection]
                      .whereType<String>()
                      .where((part) => part.isNotEmpty)
                      .join(' • '),
                  style: TextStyle(
                    fontFamily: AppTheme.displayFamily,
                    color: tt.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 15.5,
                    letterSpacing: -0.25,
                  ),
                ),
                if (item.courseTitle case final String title
                    when title.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    title,
                    style: TextStyle(color: tt.textSecondary, fontSize: 13),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  [
                    '${_time(context, item.startTime)} – ${_time(context, item.endTime)}',
                    if (item.room.isNotEmpty) item.room,
                  ].join('  ·  '),
                  style: TextStyle(
                    color: tt.textSecondary,
                    fontSize: 12,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
