import 'package:flutter/material.dart';

class NotificationSettings {
  final bool enabled;

  /// How many days before the deadline to start sending reminders.
  /// Default is 1 (1 day before due date).
  /// 0 = Same day, 1 = 1 day before, 2 = 2 days before (notifies at 2d and 1d), etc.
  final int daysBefore;

  /// How many reminders to send each reminder day (1, 2, or 3).
  final int timesPerDay;

  /// First reminder time of day (default 9:00 AM).
  final int notifyHour;
  final int notifyMinute;

  const NotificationSettings({
    this.enabled = true,
    this.daysBefore = 1,
    this.timesPerDay = 1,
    this.notifyHour = 9,
    this.notifyMinute = 0,
  });

  TimeOfDay get notifyTime => TimeOfDay(hour: notifyHour, minute: notifyMinute);

  String get formattedTime {
    final hour12 = notifyHour % 12 == 0 ? 12 : notifyHour % 12;
    final minStr = notifyMinute.toString().padLeft(2, '0');
    final period = notifyHour < 12 ? 'AM' : 'PM';
    return '$hour12:$minStr $period';
  }

  String get scheduleDescription {
    if (!enabled) return 'Deadline notifications are turned off.';
    final dayText = daysBefore == 0
        ? 'on the due date'
        : daysBefore == 1
            ? '1 day before deadline'
            : 'starting $daysBefore days before deadline (each day until due)';
    final freqText = timesPerDay == 1
        ? '1× per day at $formattedTime'
        : '$timesPerDay× per day starting at $formattedTime';
    return 'Notifies $dayText • $freqText.';
  }

  NotificationSettings copyWith({
    bool? enabled,
    int? daysBefore,
    int? timesPerDay,
    int? notifyHour,
    int? notifyMinute,
  }) {
    return NotificationSettings(
      enabled: enabled ?? this.enabled,
      daysBefore: daysBefore ?? this.daysBefore,
      timesPerDay: timesPerDay ?? this.timesPerDay,
      notifyHour: notifyHour ?? this.notifyHour,
      notifyMinute: notifyMinute ?? this.notifyMinute,
    );
  }

  Map<String, String> toKeyValues() {
    return {
      'notif_enabled': enabled ? '1' : '0',
      'notif_days_before': daysBefore.toString(),
      'notif_times_per_day': timesPerDay.toString(),
      'notif_hour': notifyHour.toString(),
      'notif_minute': notifyMinute.toString(),
    };
  }

  factory NotificationSettings.fromKeyValues(Map<String, String> values) {
    final enabled = (values['notif_enabled'] ?? '1') == '1';
    final daysBefore =
        (int.tryParse(values['notif_days_before'] ?? '') ?? 1).clamp(0, 14);
    final timesPerDay =
        (int.tryParse(values['notif_times_per_day'] ?? '') ?? 1).clamp(1, 3);
    final notifyHour =
        (int.tryParse(values['notif_hour'] ?? '') ?? 9).clamp(0, 23);
    final notifyMinute =
        (int.tryParse(values['notif_minute'] ?? '') ?? 0).clamp(0, 59);

    return NotificationSettings(
      enabled: enabled,
      daysBefore: daysBefore,
      timesPerDay: timesPerDay,
      notifyHour: notifyHour,
      notifyMinute: notifyMinute,
    );
  }
}
