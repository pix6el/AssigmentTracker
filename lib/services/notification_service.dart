import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/assignment.dart';
import '../models/notification_settings.dart';
import '../models/subject_tag.dart';

class ScheduledReminder {
  final int id;
  final String title;
  final String body;
  final DateTime triggerAt;

  const ScheduledReminder({
    required this.id,
    required this.title,
    required this.body,
    required this.triggerAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'triggerAtMillis': triggerAt.millisecondsSinceEpoch,
      };
}

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  static const _channel = MethodChannel('com.assignmenttracker/notifications');

  /// Builds all future deadline reminders for pending assignments according to [settings].
  ///
  /// Example:
  /// - `daysBefore = 1, timesPerDay = 1` (default): 1 reminder 1 day before deadline.
  /// - `daysBefore = 2, timesPerDay = 1`: 1 reminder 2 days before AND 1 reminder 1 day before.
  /// - `daysBefore = 2, timesPerDay = 2`: 2 reminders 2 days before AND 2 reminders 1 day before.
  /// - `daysBefore = 0`: reminders on the due date itself.
  List<ScheduledReminder> buildSchedule({
    required List<Assignment> assignments,
    required List<SubjectTag> tags,
    required NotificationSettings settings,
    DateTime? now,
  }) {
    if (!settings.enabled) return const [];

    final currentTime = now ?? DateTime.now();
    final tagById = {
      for (final tag in tags)
        if (tag.id != null) tag.id!: tag,
    };

    final reminders = <ScheduledReminder>[];
    final dueFormatter = DateFormat('EEE, MMM d • h:mm a');

    for (final assignment in assignments) {
      if (assignment.isCompleted) continue;
      if (!assignment.deadline.isAfter(currentTime)) continue;

      final assignmentId = assignment.id ?? assignment.title.hashCode.abs() % 10000;
      final tag = assignment.subjectId != null
          ? tagById[assignment.subjectId!]
          : null;
      final subjectPrefix = tag != null ? '[${tag.name}] ' : '';
      final dueLabel = dueFormatter.format(assignment.deadline);

      // Days before deadline to notify:
      // - daysBefore == 0 -> [0] (same day)
      // - daysBefore >= 1 -> [daysBefore, ..., 1] (e.g., 2 -> [2, 1])
      final dayOffsets = settings.daysBefore == 0
          ? const [0]
          : [for (int d = settings.daysBefore; d >= 1; d--) d];

      // Hour offsets within each reminder day
      final hourOffsets = switch (settings.timesPerDay) {
        2 => const [0, 6],
        3 => const [0, 4, 8],
        _ => const [0],
      };

      for (final daysBefore in dayOffsets) {
        final targetDate = assignment.deadline.subtract(Duration(days: daysBefore));

        for (var slot = 0; slot < hourOffsets.length; slot++) {
          final hour = (settings.notifyHour + hourOffsets[slot]).clamp(0, 22);
          var trigger = DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            hour,
            settings.notifyMinute,
          );

          // If same-day reminder time is after the deadline, fall back to 2h before deadline
          if (daysBefore == 0 && !trigger.isBefore(assignment.deadline)) {
            if (slot > 0) continue;
            trigger = assignment.deadline.subtract(const Duration(hours: 2));
          }

          if (!trigger.isAfter(currentTime) ||
              !trigger.isBefore(assignment.deadline)) {
            continue;
          }

          final whenLabel = switch (daysBefore) {
            0 => 'Due Today',
            1 => 'Due Tomorrow',
            _ => 'Due in $daysBefore Days',
          };

          final uniqueId =
              (assignmentId * 100) + (daysBefore * 5) + slot + 1000;

          reminders.add(
            ScheduledReminder(
              id: uniqueId,
              title: '$whenLabel: $subjectPrefix${assignment.title}',
              body: 'Deadline: $dueLabel',
              triggerAt: trigger,
            ),
          );
        }
      }
    }

    reminders.sort((a, b) => a.triggerAt.compareTo(b.triggerAt));
    return reminders;
  }

  /// Schedules all upcoming deadline notifications on Android.
  Future<void> syncReminders({
    required List<Assignment> assignments,
    required List<SubjectTag> tags,
    required NotificationSettings settings,
  }) async {
    final reminders = buildSchedule(
      assignments: assignments,
      tags: tags,
      settings: settings,
    );

    try {
      await _channel.invokeMethod<bool>(
        'syncNotifications',
        {
          'notificationsJson':
              jsonEncode(reminders.map((r) => r.toJson()).toList()),
        },
      );
    } catch (_) {
      // Ignore on non-Android platforms or during unit tests
    }
  }

  Future<bool> requestPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> sendTestNotification() async {
    try {
      final sent = await _channel.invokeMethod<bool>('sendTestNotification');
      return sent ?? false;
    } catch (_) {
      return false;
    }
  }
}
