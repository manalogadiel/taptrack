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
  static const _hourHeight = 60.0;
  static const _gutter = 42.0;
  static const _headerHeight = 34.0;
  static const _visibleDays = 3;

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
    final gridHeight = (last - first) * _hourHeight + 16;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availDaysWidth = math.max(288.0, constraints.maxWidth - _gutter);
        final column = availDaysWidth / _visibleDays;
        final totalDaysWidth = column * 7;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _gutter,
                  child: Column(
                    children: [
                      const SizedBox(height: _headerHeight),
                      SizedBox(
                        height: gridHeight,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            for (var h = first; h <= last; h++)
                              Positioned(
                                top: (h - first) * _hourHeight - 6,
                                left: 0,
                                right: 6,
                                child: Text(
                                  '${h.toString().padLeft(2, '0')}:00',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: 11,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: totalDaysWidth,
                      child: Column(
                        children: [
                          SizedBox(
                            height: _headerHeight,
                            child: Row(
                              children: [
                                for (var i = 0; i < 7; i++)
                                  SizedBox(
                                    width: column,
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
                          ),
                          SizedBox(
                            height: gridHeight,
                            child: Stack(
                              children: [
                                Positioned(
                                  left: column * (today - 1),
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
                                    child: Divider(
                                      height: 1,
                                      color: colors.surfaceHighest,
                                    ),
                                  ),
                                for (var day = 0; day < days.length; day++)
                                  for (final event in days[day])
                                    _buildEventBlock(
                                      colors: colors,
                                      day: day,
                                      column: column,
                                      first: first,
                                      event: event,
                                    ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Center(child: Text('No classes')),
              ),
          ],
        );
      },
    );
  }

  Widget _buildEventBlock({
    required TapTrackColors colors,
    required int day,
    required double column,
    required int first,
    required _WeekSegment event,
  }) {
    final blockHeight = math.max(
      26.0,
      (event.end - event.start) / 60 * _hourHeight - 4,
    );
    final room = event.item.room.trim();

    return Positioned(
      left: column * day + (column / event.lanes) * event.lane + 3,
      width: math.max(1, column / event.lanes - 6),
      top: (event.start / 60 - first) * _hourHeight + 2,
      height: blockHeight,
      child: Tooltip(
        message:
            '${event.item.courseTitle ?? event.item.courseCode}  ${event.item.startTime}',
        child: Material(
          color: colors.surfaceHighest,
          borderRadius: BorderRadius.circular(8),
          clipBehavior: Clip.hardEdge,
          child: InkWell(
            onTap: () => onSelect(event.item),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    event.item.courseCode ?? 'Class',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.accentLight,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
                  ),
                  if (blockHeight >= 40 && room.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      room,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        height: 1.15,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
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
