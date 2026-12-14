import 'package:flutter/services.dart';

import '../models/assignment.dart';
import '../models/subject_tag.dart';

enum CalendarFetchStatus {
  ok,
  permissionDenied,
  unsupported,
  error,
}

class DeviceCalendar {
  final String id;
  final String displayName;
  final String accountName;
  final String ownerAccount;
  final int colorValue;
  final bool isClassroom;
  final bool isVisible;

  const DeviceCalendar({
    required this.id,
    required this.displayName,
    required this.accountName,
    required this.ownerAccount,
    required this.colorValue,
    required this.isClassroom,
    required this.isVisible,
  });

  factory DeviceCalendar.fromMap(Map<dynamic, dynamic> map) {
    final displayName =
        (map['displayName'] as String?)?.trim().isNotEmpty == true
            ? (map['displayName'] as String).trim()
            : 'Calendar';
    final rawColor = (map['color'] as num?)?.toInt();

    return DeviceCalendar(
      id: map['id']?.toString() ?? '',
      displayName: displayName,
      accountName: (map['accountName'] as String?)?.trim() ?? '',
      ownerAccount: (map['ownerAccount'] as String?)?.trim() ?? '',
      colorValue: ClassroomCalendarService.normalizeColor(
        rawColor,
        displayName,
      ),
      isClassroom: (map['isClassroom'] as bool?) ?? false,
      isVisible: (map['isVisible'] as bool?) ?? true,
    );
  }
}

class DeviceCalendarEvent {
  final String eventId;
  final String calendarId;
  final String calendarName;
  final int calendarColorValue;
  final String title;
  final String description;
  final int beginMillis;
  final int endMillis;
  final bool allDay;

  const DeviceCalendarEvent({
    required this.eventId,
    required this.calendarId,
    required this.calendarName,
    required this.calendarColorValue,
    required this.title,
    required this.description,
    required this.beginMillis,
    required this.endMillis,
    required this.allDay,
  });

  String get cleanedTitle => ClassroomCalendarService.cleanEventTitle(title);

  DateTime get resolvedDeadline =>
      ClassroomCalendarService.resolveEventDeadline(beginMillis, allDay);

  factory DeviceCalendarEvent.fromMap(Map<dynamic, dynamic> map) {
    final calendarName =
        (map['calendarName'] as String?)?.trim().isNotEmpty == true
            ? (map['calendarName'] as String).trim()
            : 'Calendar';
    final rawColor = (map['calendarColor'] as num?)?.toInt();

    return DeviceCalendarEvent(
      eventId: map['eventId']?.toString() ?? '',
      calendarId: map['calendarId']?.toString() ?? '',
      calendarName: calendarName,
      calendarColorValue: ClassroomCalendarService.normalizeColor(
        rawColor,
        calendarName,
      ),
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      beginMillis: (map['beginMillis'] as num?)?.toInt() ?? 0,
      endMillis: (map['endMillis'] as num?)?.toInt() ?? 0,
      allDay: (map['allDay'] as bool?) ?? false,
    );
  }
}

class DeviceCalendarsResult {
  final CalendarFetchStatus status;
  final List<DeviceCalendar> calendars;
  final String? errorMessage;

  const DeviceCalendarsResult({
    required this.status,
    this.calendars = const [],
    this.errorMessage,
  });
}

class DeviceEventsResult {
  final CalendarFetchStatus status;
  final List<DeviceCalendarEvent> events;
  final String? errorMessage;

  const DeviceEventsResult({
    required this.status,
    this.events = const [],
    this.errorMessage,
  });
}

class ClassroomImportSummary {
  final int importedCount;
  final int skippedCount;
  final int tagsAdded;

  const ClassroomImportSummary({
    required this.importedCount,
    required this.skippedCount,
    required this.tagsAdded,
  });
}

class ClassroomCalendarService {
  ClassroomCalendarService._();

  static final ClassroomCalendarService instance = ClassroomCalendarService._();
  static const _channel = MethodChannel('com.assignmenttracker/calendar');

  static int normalizeColor(int? rawColor, String fallbackSeed) {
    if (rawColor != null && rawColor != 0) {
      return 0xFF000000 | (rawColor & 0x00FFFFFF);
    }
    final seed = fallbackSeed.trim().toLowerCase();
    final idx = seed.hashCode.abs() % kTagColorPalette.length;
    return kTagColorPalette[idx];
  }

  static String cleanEventTitle(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final prefixRegex = RegExp(
      r'^assignment\s*[:\-]\s*',
      caseSensitive: false,
    );
    final match = prefixRegex.firstMatch(trimmed);
    if (match != null) {
      final stripped = trimmed.substring(match.end).trim();
      if (stripped.isNotEmpty) return stripped;
    }
    return trimmed;
  }

  static DateTime resolveEventDeadline(int beginMillis, bool allDay) {
    if (allDay) {
      final utc = DateTime.fromMillisecondsSinceEpoch(beginMillis, isUtc: true);
      return DateTime(utc.year, utc.month, utc.day, 23, 59);
    }
    return DateTime.fromMillisecondsSinceEpoch(beginMillis);
  }

  static List<String> buildSourceKeys(List<DeviceCalendarEvent> events) {
    final counts = <String, int>{};
    for (final e in events) {
      final base = '${e.calendarId}:${e.eventId}';
      counts[base] = (counts[base] ?? 0) + 1;
    }
    return events.map((e) {
      final base = '${e.calendarId}:${e.eventId}';
      if ((counts[base] ?? 0) > 1) {
        return '${Assignment.externalCalendarPrefix}$base:${e.beginMillis}';
      }
      return '${Assignment.externalCalendarPrefix}$base';
    }).toList();
  }

  Future<DeviceCalendarsResult> getReadableCalendars({
    bool requestPermission = true,
  }) async {
    try {
      final response = await _channel.invokeMapMethod<String, dynamic>(
        'getReadableCalendars',
        {'requestPermission': requestPermission},
      );
      final status = response?['status'] as String?;
      if (status == 'permission_denied') {
        return const DeviceCalendarsResult(
          status: CalendarFetchStatus.permissionDenied,
          errorMessage: 'Calendar read permission is required to list calendars.',
        );
      }
      if (status != 'ok') {
        return const DeviceCalendarsResult(
          status: CalendarFetchStatus.error,
          errorMessage: 'Could not read device calendars.',
        );
      }

      final rawCalendars = response?['calendars'];
      final calendars = <DeviceCalendar>[];
      if (rawCalendars is List) {
        for (final item in rawCalendars) {
          if (item is Map) {
            final parsed = DeviceCalendar.fromMap(item);
            if (parsed.id.isNotEmpty) {
              calendars.add(parsed);
            }
          }
        }
      }
      return DeviceCalendarsResult(
        status: CalendarFetchStatus.ok,
        calendars: calendars,
      );
    } on MissingPluginException {
      return const DeviceCalendarsResult(
        status: CalendarFetchStatus.unsupported,
        errorMessage: 'Classroom calendar sync is only available on Android.',
      );
    } on PlatformException catch (e) {
      return DeviceCalendarsResult(
        status: CalendarFetchStatus.error,
        errorMessage: e.message ?? 'Could not read device calendars.',
      );
    }
  }

  Future<DeviceEventsResult> getEventsForCalendars({
    required List<String> calendarIds,
    int pastDays = 7,
    int futureDays = 180,
    bool requestPermission = true,
    DateTime? now,
  }) async {
    if (calendarIds.isEmpty) {
      return const DeviceEventsResult(
        status: CalendarFetchStatus.ok,
        events: [],
      );
    }

    try {
      final refNow = now ?? DateTime.now();
      final cutoffStart = DateTime(
        refNow.year,
        refNow.month,
        refNow.day,
      ).subtract(Duration(days: pastDays));
      // Buffer by 1 day before cutoffStart so UTC all-day timestamps aren't missed.
      final queryStart = cutoffStart.subtract(const Duration(days: 1));
      final queryEnd = refNow.add(Duration(days: futureDays));

      final response = await _channel.invokeMapMethod<String, dynamic>(
        'getCalendarEvents',
        {
          'calendarIds': calendarIds,
          'startMillis': queryStart.millisecondsSinceEpoch,
          'endMillis': queryEnd.millisecondsSinceEpoch,
          'requestPermission': requestPermission,
        },
      );

      final status = response?['status'] as String?;
      if (status == 'permission_denied') {
        return const DeviceEventsResult(
          status: CalendarFetchStatus.permissionDenied,
          errorMessage: 'Calendar read permission is required to sync events.',
        );
      }
      if (status != 'ok') {
        return const DeviceEventsResult(
          status: CalendarFetchStatus.error,
          errorMessage: 'Could not read calendar events.',
        );
      }

      final rawEvents = response?['events'];
      final events = <DeviceCalendarEvent>[];
      if (rawEvents is List) {
        for (final item in rawEvents) {
          if (item is Map) {
            final parsed = DeviceCalendarEvent.fromMap(item);
            if (parsed.cleanedTitle.isEmpty) continue;
            if (parsed.resolvedDeadline.isBefore(cutoffStart)) continue;
            events.add(parsed);
          }
        }
      }
      return DeviceEventsResult(
        status: CalendarFetchStatus.ok,
        events: events,
      );
    } on MissingPluginException {
      return const DeviceEventsResult(
        status: CalendarFetchStatus.unsupported,
        errorMessage: 'Classroom calendar sync is only available on Android.',
      );
    } on PlatformException catch (e) {
      return DeviceEventsResult(
        status: CalendarFetchStatus.error,
        errorMessage: e.message ?? 'Could not read calendar events.',
      );
    }
  }
}
