import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';

/// Schediel's wall-clock timetable and overlapping event lanes for weekly classes.
class ScheduleWeekGrid extends StatelessWidget {
  const ScheduleWeekGrid({
    super.key,
    required this.items,
    required this.today,
    required this.onSelect,
  });

  final List<ScheduleItem> items;
  final int today;
  final ValueChanged<ScheduleItem> onSelect;
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _hourHeight = 56.0;
  static const _gutter = 38.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.tt;
    final days = List.generate(7, (i) => _segments(i + 1));
    final events = days.expand((day) => day);
    final first = events.fold(
      8,
      (hour, event) => math.min(hour, event.start ~/ 60),
    );
    final last = events.fold(
      17,
      (hour, event) => math.max(hour, (event.end / 60).ceil()),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = math.max(326.0, constraints.maxWidth);
        final column = (width - _gutter) / 7;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: width,
            child: Column(
              children: [
                Row(
                  children: [
                    const SizedBox(width: _gutter),
                    for (var i = 0; i < 7; i++)
                      SizedBox(
                        width: column,
                        height: 32,
                        child: Center(
                          child: Text(
                            _days[i],
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: i + 1 == today
                                  ? colors.accentLight
                                  : colors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(
                  height: (last - first) * _hourHeight + 16,
                  child: Stack(
                    children: [
                      Positioned(
                        left: _gutter + column * (today - 1),
                        top: 0,
                        bottom: 0,
                        width: column,
                        child: ColoredBox(
                          color: colors.accent.withValues(alpha: .06),
                        ),
                      ),
                      for (var h = first; h <= last; h++)
                        Positioned(
                          top: (h - first) * _hourHeight,
                          left: 0,
                          right: 0,
                          child: Row(
                            children: [
                              SizedBox(
                                width: _gutter,
                                child: Text(
                                  '${h.toString().padLeft(2, '0')}:00',
                                  style: TextStyle(
                                    color: colors.textMuted,
                                    fontSize: 10.5,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Divider(
                                  height: 1,
                                  color: colors.borderSubtle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      for (var day = 0; day < days.length; day++)
                        for (final event in days[day])
                          Positioned(
                            left:
                                _gutter +
                                column * day +
                                (column / event.lanes) * event.lane +
                                2,
                            width: math.max(1, column / event.lanes - 4),
                            top: (event.start / 60 - first) * _hourHeight + 2,
                            height: math.max(
                              20,
                              (event.end - event.start) / 60 * _hourHeight - 4,
                            ),
                            child: Tooltip(
                              message:
                                  '${event.item.courseTitle ?? event.item.courseCode}  ${event.item.startTime}',
                              child: Material(
                                color: colors.accent.withValues(
                                  alpha:
                                      Theme.of(context).brightness ==
                                          Brightness.dark
                                      ? 0.22
                                      : 0.12,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(7),
                                  side: BorderSide(
                                    color: colors.accent.withValues(alpha: 0.35),
                                  ),
                                ),
                                clipBehavior: Clip.hardEdge,
                                child: InkWell(
                                  onTap: () => onSelect(event.item),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 3,
                                    ),
                                    child: Text(
                                      event.item.courseCode ?? 'Class',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color:
                                            Theme.of(context).brightness ==
                                                Brightness.dark
                                            ? colors.accentLight
                                            : colors.accentDeep,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
                if (items.isEmpty) const Text('No classes'),
              ],
            ),
          ),
        );
      },
    );
  }

  List<_WeekSegment> _segments(int day) {
    final result = <_WeekSegment>[];
    for (final item in items.where((item) => item.dayOfWeek == day)) {
      final start = _minutes(item.startTime);
      final end = _minutes(item.endTime);
      if (start == null || end == null || end <= start) continue;
      result.add(
        _WeekSegment(item, start, math.min(1440, math.max(end, start + 24))),
      );
    }
    result.sort((a, b) => a.start.compareTo(b.start));
    final laneEnds = <int>[];
    final cluster = <_WeekSegment>[];
    void finishCluster() {
      for (final event in cluster) {
        event.lanes = laneEnds.length;
      }
      cluster.clear();
      laneEnds.clear();
    }

    for (final event in result) {
      if (laneEnds.every((end) => end <= event.start)) finishCluster();
      final open = laneEnds.indexWhere((end) => end <= event.start);
      event.lane = open == -1 ? laneEnds.length : open;
      if (open == -1) {
        laneEnds.add(event.end);
      } else {
        laneEnds[open] = event.end;
      }
      cluster.add(event);
    }
    finishCluster();
    return result;
  }

  int? _minutes(String time) {
    final match = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(time);
    if (match == null) return null;
    final hour = int.parse(match[1]!);
    final minute = int.parse(match[2]!);
    return hour < 24 && minute < 60 ? hour * 60 + minute : null;
  }
}

class _WeekSegment {
  _WeekSegment(this.item, this.start, this.end);
  final ScheduleItem item;
  final int start;
  final int end;
  int lane = 0;
  int lanes = 1;
}
