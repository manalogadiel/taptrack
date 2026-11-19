import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';

class StudentScheduleScreen extends StatelessWidget {
  const StudentScheduleScreen({
    super.key,
    required this.schedule,
    required this.idRegistered,
  });

  final ValueListenable<List<ScheduleItem>> schedule;
  final bool idRegistered;

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  String _time(BuildContext context, String value) {
    final parts = value.split(':');
    final time = TimeOfDay(
      hour: int.parse(parts[0]),
      minute: int.parse(parts[1]),
    );
    return time.format(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Schedule')),
    body: SafeArea(
      child: ValueListenableBuilder(
        valueListenable: schedule,
        builder: (context, items, _) {
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  idRegistered
                      ? 'Classes appear here after your professor adds you and both phones sync.'
                      : 'Register your school ID to receive your classes.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.tt.textSecondary),
                ),
              ),
            );
          }
          final byDay = <int, List<ScheduleItem>>{};
          for (final item in items) {
            (byDay[item.dayOfWeek] ??= []).add(item);
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              for (final day in byDay.entries) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                  child: Text(
                    _weekdays[day.key - 1],
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                for (final item in day.value)
                  Card(
                    child: ListTile(
                      title: Text(
                        [item.courseCode, item.courseSection]
                            .whereType<String>()
                            .where((part) => part.isNotEmpty)
                            .join(' • '),
                      ),
                      subtitle: Text(
                        [
                          if (item.courseTitle case final String title
                              when title.isNotEmpty)
                            title,
                          '${_time(context, item.startTime)} – ${_time(context, item.endTime)}',
                          if (item.room.isNotEmpty) item.room,
                        ].join('\n'),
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
