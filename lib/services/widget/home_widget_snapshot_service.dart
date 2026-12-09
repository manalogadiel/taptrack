import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:taptrack/data/models/models.dart';

class HomeWidgetSnapshotService {
  static const _channel = MethodChannel(
    'dev.taptrack.taptrack/schedule_widget',
  );

  void listenForLinks(void Function() handler) {
    if (!Platform.isAndroid) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'scanLinkAvailable') handler();
    });
  }

  void stopListening() {
    if (Platform.isAndroid) _channel.setMethodCallHandler(null);
  }

  Future<Uri?> takeScanLink() async {
    if (!Platform.isAndroid) return null;
    try {
      final value = await _channel.invokeMethod<String>('takeScanLink');
      return value == null ? null : Uri.tryParse(value);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> publish(AppRole? role, List<ScheduleItem> items) async {
    if (!Platform.isAndroid) return;
    try {
      await _channel.invokeMethod<void>(
        'publish',
        jsonEncode({
          'signedIn': role != null,
          'professor': role == AppRole.professor,
          'items': [
            for (final item in items)
              {
                'courseId': item.courseId,
                'label': item.courseCode ?? item.courseTitle ?? 'Class',
                'section': item.courseSection ?? '',
                'day': item.dayOfWeek,
                'start': item.startTime,
                'end': item.endTime,
                'room': item.room,
              },
          ],
        }),
      );
    } on PlatformException {
      // Offline attendance is independent of the optional launcher widget.
    } on MissingPluginException {
      return;
    }
  }
}
