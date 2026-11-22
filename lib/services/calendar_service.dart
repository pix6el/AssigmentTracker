import 'package:flutter/services.dart';

import '../models/app_settings.dart';
import '../models/assignment.dart';
import '../models/subject_tag.dart';

enum CalendarSyncStatus {
  synced,
  intentOpened,
  inAppOnly,
  noCalendarApp,
  error,
}

class CalendarSyncResult {
  final CalendarSyncStatus status;
  final String? eventId;
  final String? message;

  const CalendarSyncResult({
    required this.status,
    this.eventId,
    this.message,
  });
}

class CalendarService {
  CalendarService._();

  static final CalendarService instance = CalendarService._();
  static const _channel = MethodChannel('com.assignmenttracker/calendar');

  String _buildEventTitle(Assignment assignment, SubjectTag? tag) {
    if (tag != null && tag.name.trim().isNotEmpty) {
      return '[${tag.name}] ${assignment.title}';
    }
    return assignment.title;
  }

  String _buildEventDescription(Assignment assignment, SubjectTag? tag) {
    final lines = <String>[];
    if (tag != null && tag.name.trim().isNotEmpty) {
      lines.add('Subject: ${tag.name}');
    }
    if (assignment.description.trim().isNotEmpty) {
      lines.add(assignment.description.trim());
    }
    lines.add('Tracked with Assignment Tracker');
    return lines.join('\n\n');
  }

  /// Handles calendar action according to the user's Calendar setting:
  /// - [CalendarAppMode.inAppOnly]: stays inside the app's built-in Calendar tab.
  /// - [CalendarAppMode.defaultAndroid]: opens Android's default Calendar app.
  /// - [CalendarAppMode.askEveryTime]: opens Android's app chooser to pick any Calendar app.
  Future<CalendarSyncResult> upsertDeadlineEvent(
    Assignment assignment,
    SubjectTag? tag, {
    AppSettings settings = const AppSettings(),
  }) async {
    switch (settings.calendarMode) {
      case CalendarAppMode.inAppOnly:
        return const CalendarSyncResult(status: CalendarSyncStatus.inAppOnly);
      case CalendarAppMode.defaultAndroid:
        return openInCalendarApp(assignment, tag, alwaysAsk: false);
      case CalendarAppMode.askEveryTime:
        return openInCalendarApp(assignment, tag, alwaysAsk: true);
    }
  }

  /// Opens Android's default Calendar app or the app chooser pre-filled with the deadline.
  Future<CalendarSyncResult> openInCalendarApp(
    Assignment assignment,
    SubjectTag? tag, {
    bool alwaysAsk = false,
  }) async {
    try {
      final startMillis = assignment.deadline.millisecondsSinceEpoch;
      final endMillis = assignment.deadline
          .add(const Duration(hours: 1))
          .millisecondsSinceEpoch;

      final response = await _channel.invokeMapMethod<String, dynamic>(
        'openCalendarInsert',
        {
          'title': _buildEventTitle(assignment, tag),
          'description': _buildEventDescription(assignment, tag),
          'startMillis': startMillis,
          'endMillis': endMillis,
          'alwaysAsk': alwaysAsk,
        },
      );

      final status = response?['status'] as String?;
      if (status == 'intent_opened') {
        return const CalendarSyncResult(status: CalendarSyncStatus.intentOpened);
      }
      if (status == 'no_calendar_app') {
        return const CalendarSyncResult(
          status: CalendarSyncStatus.noCalendarApp,
          message: 'No Calendar app found on this device.',
        );
      }
      return const CalendarSyncResult(
        status: CalendarSyncStatus.error,
        message: 'Could not open Calendar app.',
      );
    } on PlatformException catch (e) {
      return CalendarSyncResult(
        status: CalendarSyncStatus.error,
        message: e.message ?? 'Could not open Calendar app.',
      );
    } on MissingPluginException {
      return const CalendarSyncResult(
        status: CalendarSyncStatus.error,
        message: 'Calendar integration is only available on Android.',
      );
    }
  }

  /// Deletes a previously synced event from the device's Calendar if one exists.
  Future<bool> deleteDeadlineEvent(String? eventId) async {
    if (eventId == null || eventId.isEmpty) return false;
    try {
      final deleted = await _channel.invokeMethod<bool>(
        'deleteEvent',
        {'eventId': eventId},
      );
      return deleted ?? false;
    } catch (_) {
      return false;
    }
  }
}
