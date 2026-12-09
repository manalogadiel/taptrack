import 'dart:convert';
import 'dart:io' show gzip;

import 'package:taptrack/data/models/models.dart';

export 'package:taptrack/data/models/models.dart' show SchedielDraft;

class SchedielImportResult {
  const SchedielImportResult({required this.items, required this.skippedCount});

  final List<SchedielDraft> items;
  final int skippedCount;
}

/// Parses Schediel JSON exports and offline `schediel://` share links.
class SchedielImportParser {
  static final _directShare = RegExp(
    r'schediel://import\?v=(\d+)#([A-Za-z0-9_-]+)',
  );
  static const _shareLimit = 512 * 1024;

  static SchedielImportResult parse(String rawInput) {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return const SchedielImportResult(items: [], skippedCount: 0);
    }

    final resolvedJson = _unwrapPayload(trimmed);
    if (resolvedJson == null) {
      return const SchedielImportResult(items: [], skippedCount: 1);
    }

    try {
      final decoded = jsonDecode(resolvedJson);
      final rawList = _extractEntryList(decoded);
      if (rawList == null) {
        return const SchedielImportResult(items: [], skippedCount: 1);
      }

      final items = <SchedielDraft>[];
      var skipped = 0;

      for (final entry in rawList) {
        final drafts = entry is Map && entry.containsKey('time')
            ? _parseSharedItem(entry)
            : [_parseEntry(entry)].whereType<SchedielDraft>().toList();
        if (drafts.isEmpty) {
          skipped++;
        } else {
          items.addAll(drafts);
        }
      }

      return SchedielImportResult(items: items, skippedCount: skipped);
    } catch (_) {
      return const SchedielImportResult(items: [], skippedCount: 1);
    }
  }

  static String? _unwrapPayload(String input) {
    if (input.startsWith('{') || input.startsWith('[')) {
      return input;
    }

    final match = _directShare.firstMatch(input);
    if (match != null) {
      if (match[1] != '1' || match[2]!.length > _shareLimit * 2) return null;
      try {
        final packed = base64Url.decode(base64Url.normalize(match[2]!));
        final output = _ScheduleShareSink(_shareLimit);
        final inflater = gzip.decoder.startChunkedConversion(output);
        for (var offset = 0; offset < packed.length; offset += 1024) {
          final end = (offset + 1024).clamp(0, packed.length);
          inflater.add(packed.sublist(offset, end));
        }
        inflater.close();
        return utf8.decode(output.bytes);
      } on FormatException {
        return null;
      }
    }
    String? encoded;
    if (input.startsWith('schediel://')) {
      final uri = Uri.tryParse(input);
      if (uri == null) return null;
      encoded =
          uri.queryParameters['data'] ??
          uri.queryParameters['payload'] ??
          uri.queryParameters['s'];
      if (encoded == null || encoded.isEmpty) {
        final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
        if (segments.isNotEmpty) encoded = segments.last;
      }
    } else {
      encoded = input;
    }

    if (encoded == null || encoded.isEmpty) return null;
    try {
      final normalized = base64Url.normalize(encoded.trim());
      return utf8.decode(base64Url.decode(normalized));
    } catch (_) {
      return null;
    }
  }

  static List<dynamic>? _extractEntryList(dynamic decoded) {
    if (decoded is List) return decoded;
    if (decoded is Map<String, dynamic>) {
      for (final key in const ['classes', 'schedules', 'items', 'courses']) {
        final value = decoded[key];
        if (value is List) return value;
      }
    }
    return null;
  }

  /// TapTrack uses a recurring weekly timetable. Project timed weekly/daily
  /// Schediel series into that timetable, skipping unsupported occurrences.
  static List<SchedielDraft> _parseSharedItem(Map item) {
    final time = item['time'];
    final rule = item['recurrence'];
    final title = item['title'];
    if (time is! Map ||
        time['kind'] != 'timed' ||
        rule is! Map ||
        title is! String ||
        title.trim().isEmpty ||
        rule['interval'] != 1 ||
        (time['endDayOffset'] ?? 0) != 0) {
      return [];
    }
    final start = time['startTime'];
    final end = time['endTime'];
    if (start is! String || end is! String) return [];
    final startTime = _normalizeTime(start);
    final endTime = _normalizeTime(end);
    if (startTime == null ||
        endTime == null ||
        endTime.compareTo(startTime) <= 0) {
      return [];
    }
    final weekdays = rule['weekdays'];
    final days = switch (rule['frequency']) {
      'weekly' when weekdays is List =>
        weekdays.whereType<int>().where((day) => day >= 1 && day <= 7).toSet(),
      'daily' => {1, 2, 3, 4, 5, 6, 7},
      _ => <int>{},
    };
    final details = item['details'];
    final location = details is Map ? details['location'] : null;
    return [
      for (final day in days)
        SchedielDraft(
          courseCode: title.trim(),
          section: 'Sec A',
          courseTitle: title.trim(),
          dayOfWeek: day,
          startTime: startTime,
          endTime: endTime,
          room: location is String ? location : 'TBA',
        ),
    ];
  }

  static SchedielDraft? _parseEntry(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);

    final code = _firstNonEmpty(map, ['courseCode', 'code', 'subjectCode']);
    final title =
        _firstNonEmpty(map, ['title', 'courseTitle', 'name', 'subject']) ??
        code;
    final section =
        _firstNonEmpty(map, ['section', 'block', 'classSection']) ?? 'Sec A';
    final start = _normalizeTime(
      _firstNonEmpty(map, ['startTime', 'start', 'from']),
    );
    final end = _normalizeTime(_firstNonEmpty(map, ['endTime', 'end', 'to']));
    final room = _firstNonEmpty(map, ['room', 'venue', 'location']) ?? 'TBA';
    final day = _parseDay(map['dayOfWeek'] ?? map['day'] ?? map['weekday']);

    // Never invent a meeting time: a slot without valid times is skipped.
    if (code == null ||
        title == null ||
        day == null ||
        start == null ||
        end == null ||
        end.compareTo(start) <= 0) {
      return null;
    }

    return SchedielDraft(
      courseCode: code,
      section: section,
      courseTitle: title,
      dayOfWeek: day,
      startTime: start,
      endTime: end,
      room: room,
    );
  }

  static String? _firstNonEmpty(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final value = map[key];
      if (value is String && value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return null;
  }

  static int? _parseDay(dynamic raw) {
    if (raw is int && raw >= 1 && raw <= 7) return raw;
    if (raw is String) {
      final clean = raw.trim().toLowerCase();
      final asInt = int.tryParse(clean);
      if (asInt != null && asInt >= 1 && asInt <= 7) return asInt;
      if (clean.startsWith('mon')) return DateTime.monday;
      if (clean.startsWith('tue')) return DateTime.tuesday;
      if (clean.startsWith('wed')) return DateTime.wednesday;
      if (clean.startsWith('thu')) return DateTime.thursday;
      if (clean.startsWith('fri')) return DateTime.friday;
      if (clean.startsWith('sat')) return DateTime.saturday;
      if (clean.startsWith('sun')) return DateTime.sunday;
    }
    return null;
  }

  static String? _normalizeTime(String? raw) {
    if (raw == null) return null;
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*([AaPp][Mm])?$',
    ).firstMatch(raw.trim());
    if (match == null) return null;
    var h = int.tryParse(match.group(1)!);
    final m = int.tryParse(match.group(2)!);
    final period = match.group(3)?.toUpperCase();
    if (h == null || m == null || m > 59) return null;
    if (period != null) {
      if (h < 1 || h > 12) return null;
      h = h % 12 + (period == 'PM' ? 12 : 0);
    }
    if (h > 23) return null;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
  }
}

class _ScheduleShareSink implements Sink<List<int>> {
  _ScheduleShareSink(this.limit);
  final int limit;
  final bytes = <int>[];

  @override
  void add(List<int> chunk) {
    if (bytes.length + chunk.length > limit) {
      throw const FormatException('Schedule too large');
    }
    bytes.addAll(chunk);
  }

  @override
  void close() {}
}
