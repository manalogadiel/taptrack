import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:taptrack/core/theme/app_theme.dart';
import 'package:taptrack/data/models/models.dart';

/// Calendar-style weekly timetable with a pinned left time gutter, comfortable
/// scrollable day columns, course-coded tonal blocks, and a current-time line.
class ScheduleWeekGrid extends StatelessWidget {
  const ScheduleWeekGrid({
    super.key,
    required this.items,
    required this.today,
    required this.onSelect,
    this.courseColors = const {},
    this.now,
  });

  final List<ScheduleItem> items;
  final int today;
  final ValueChanged<ScheduleItem> onSelect;
  final Map<String, FolderColorToken> courseColors;
  final DateTime? now;

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _hourHeight = 54.0;
  static const _gutter = 46.0;
  static const _headerHeight = 38.0;
  static const _minColWidth = 88.0;

  FolderColorToken _tokenFor(String courseId) {
    final mapped = courseColors[courseId];
    if (mapped != null) return mapped;
    final tokens = FolderColorToken.values;
    return tokens[courseId.hashCode.abs() % tokens.length];
  }

  String _hourLabel(int hour) {
    final normalized = hour % 24;
    if (normalized == 0) return '12 AM';
    if (normalized < 12) return '$normalized AM';
    if (normalized == 12) return '12 PM';
    return '${normalized - 12} PM';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.tt;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final days = List.generate(7, (i) => _segments(i + 1));
    final events = days.expand((day) => day).toList();

    final int first;
    final int last;
    if (events.isEmpty) {
      first = 7;
      last = 19;
    } else {
      final minStart = events.fold(24, (h, e) => math.min(h, e.start ~/ 60));
      final maxEnd = events.fold(
        0,
        (h, e) => math.max(h, (e.end / 60).ceil()),
      );
      first = math.min(7, minStart).clamp(5, 7);
      last = math.max(19, maxEnd).clamp(19, 23);
    }

    final gridHeight = (last - first) * _hourHeight + 16;
    final current = now ?? DateTime.now();
    final nowMinutes = current.hour * 60 + current.minute;
    final showNowLine =
        today >= 1 &&
        today <= 7 &&
        nowMinutes >= first * 60 &&
        nowMinutes <= last * 60;
    final nowTop = (nowMinutes / 60 - first) * _hourHeight;

    return LayoutBuilder(
      builder: (context, constraints) {
        final availDaysWidth = math.max(0.0, constraints.maxWidth - _gutter);
        final colWidth = math.max(_minColWidth, availDaysWidth / 7);
        final totalDaysWidth = colWidth * 7;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Pinned left time column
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
                                  _hourLabel(h),
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                    color: colors.textMuted,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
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
                // Horizontally scrollable 7-day timetable
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: totalDaysWidth,
                      child: Column(
                        children: [
                          // Day headers
                          SizedBox(
                            height: _headerHeight,
                            child: Row(
                              children: [
                                for (var i = 0; i < 7; i++)
                                  SizedBox(
                                    width: colWidth,
                                    child: Center(
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: i + 1 == today
                                              ? colors.accent
                                              : Colors.transparent,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: Text(
                                          _days[i],
                                          style: TextStyle(
                                            fontFamily: i + 1 == today
                                                ? AppTheme.displayFamily
                                                : AppTheme.fontFamily,
                                            fontSize: 12.5,
                                            fontWeight: i + 1 == today
                                                ? FontWeight.w700
                                                : FontWeight.w600,
                                            color: i + 1 == today
                                                ? Colors.white
                                                : colors.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          // Grid body
                          SizedBox(
                            height: gridHeight,
                            child: Stack(
                              children: [
                                // Subtle today column wash
                                if (today >= 1 && today <= 7)
                                  Positioned(
                                    left: colWidth * (today - 1),
                                    top: 0,
                                    bottom: 0,
                                    width: colWidth,
                                    child: ColoredBox(
                                      color: colors.accent.withValues(
                                        alpha: isDark ? 0.06 : 0.05,
                                      ),
                                    ),
                                  ),
                                // Vertical day dividers
                                for (var d = 0; d < 7; d++)
                                  Positioned(
                                    left: colWidth * d,
                                    top: 0,
                                    bottom: 0,
                                    width: 0.6,
                                    child: ColoredBox(color: colors.hairline),
                                  ),
                                // Horizontal hour lines
                                for (var h = first; h <= last; h++)
                                  Positioned(
                                    top: (h - first) * _hourHeight,
                                    left: 0,
                                    right: 0,
                                    child: Divider(
                                      height: 1,
                                      thickness: 0.6,
                                      color: colors.hairline,
                                    ),
                                  ),
                                // Class blocks
                                for (var day = 0; day < days.length; day++)
                                  for (final event in days[day])
                                    _buildEventBlock(
                                      context: context,
                                      colors: colors,
                                      isDark: isDark,
                                      day: day,
                                      colWidth: colWidth,
                                      first: first,
                                      event: event,
                                    ),
                                // Subtle current-time line across today
                                if (showNowLine)
                                  Positioned(
                                    left: colWidth * (today - 1) - 3,
                                    top: nowTop - 3,
                                    width: colWidth + 3,
                                    height: 7,
                                    child: IgnorePointer(
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              color: colors.accent,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          Expanded(
                                            child: Container(
                                              height: 1.5,
                                              color: colors.accent,
                                            ),
                                          ),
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
                  ),
                ),
              ],
            ),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10, bottom: 4),
                child: Center(
                  child: Text(
                    'No classes',
                    style: TextStyle(color: colors.textMuted, fontSize: 12.5),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildEventBlock({
    required BuildContext context,
    required TapTrackColors colors,
    required bool isDark,
    required int day,
    required double colWidth,
    required int first,
    required _WeekSegment event,
  }) {
    final token = _tokenFor(event.item.courseId);
    final fill = token.surfaceTint(isDark: isDark);
    final accent = token.resolvedTint(isDark: isDark);
    final blockHeight = math.max(
      26.0,
      (event.end - event.start) / 60 * _hourHeight - 4,
    );
    final laneWidth = colWidth / event.lanes;
    final subtitleParts = <String>[
      if ((event.item.courseSection ?? '').isNotEmpty)
        event.item.courseSection!,
      if (event.item.room.isNotEmpty) event.item.room,
    ];

    return Positioned(
      left: colWidth * day + laneWidth * event.lane + 3,
      width: math.max(24, laneWidth - 6),
      top: (event.start / 60 - first) * _hourHeight + 2,
      height: blockHeight,
      child: Tooltip(
        message:
            '${event.item.courseTitle ?? event.item.courseCode} • ${event.item.startTime}–${event.item.endTime}',
        child: Material(
          color: fill,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onSelect(event.item),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 3, color: accent),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 5, 5, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          event.item.courseCode ?? 'Class',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontFamily: AppTheme.displayFamily,
                            color: colors.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                            height: 1.15,
                          ),
                        ),
                        if (blockHeight >= 36 && subtitleParts.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitleParts.first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              height: 1.15,
                            ),
                          ),
                        ],
                        if (blockHeight >= 50 && subtitleParts.length > 1) ...[
                          const SizedBox(height: 1),
                          Text(
                            subtitleParts[1],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.textMuted,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w500,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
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
