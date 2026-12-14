import 'dart:convert';

import 'package:flutter/material.dart';

enum AssignmentPriority {
  low(0, 'Low', Color(0xFF00897B)),
  medium(1, 'Medium', Color(0xFFEF6C00)),
  high(2, 'High', Color(0xFFD32F2F));

  final int dbValue;
  final String label;
  final Color color;

  const AssignmentPriority(this.dbValue, this.label, this.color);

  /// Lower rank sorts first (High = 0, Medium = 1, Low = 2).
  int get sortRank => 2 - dbValue;

  static AssignmentPriority fromDbValue(int? value) {
    for (final p in AssignmentPriority.values) {
      if (p.dbValue == value) return p;
    }
    return AssignmentPriority.medium;
  }
}

class SubtaskItem {
  final String title;
  final bool isDone;

  const SubtaskItem({
    required this.title,
    this.isDone = false,
  });

  SubtaskItem copyWith({
    String? title,
    bool? isDone,
  }) {
    return SubtaskItem(
      title: title ?? this.title,
      isDone: isDone ?? this.isDone,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'isDone': isDone,
      };

  factory SubtaskItem.fromJson(Map<String, dynamic> json) {
    return SubtaskItem(
      title: (json['title'] as String?) ?? '',
      isDone: (json['isDone'] as bool?) ?? false,
    );
  }
}

class Assignment {
  static const String externalCalendarPrefix = 'ext_cal:';

  final int? id;
  final String title;
  final String description;
  final DateTime deadline;
  final int? subjectId;
  final bool isCompleted;
  final String? calendarEventId;
  final DateTime createdAt;
  final AssignmentPriority priority;
  final List<SubtaskItem> subtasks;
  final String? syncId;
  final int updatedAtMillis;

  const Assignment({
    this.id,
    required this.title,
    this.description = '',
    required this.deadline,
    this.subjectId,
    this.isCompleted = false,
    this.calendarEventId,
    required this.createdAt,
    this.priority = AssignmentPriority.medium,
    this.subtasks = const [],
    this.syncId,
    this.updatedAtMillis = 0,
  });

  bool get isOverdue => !isCompleted && deadline.isBefore(DateTime.now());

  bool get isDueSoon {
    if (isCompleted || isOverdue) return false;
    final diff = deadline.difference(DateTime.now());
    return diff.inHours <= 48;
  }

  int get completedSubtasksCount => subtasks.where((s) => s.isDone).length;

  double get subtaskProgress =>
      subtasks.isEmpty ? 0 : completedSubtasksCount / subtasks.length;

  bool get isImportedFromCalendar =>
      calendarEventId != null &&
      calendarEventId!.startsWith(externalCalendarPrefix);

  bool get hasAppSyncedCalendarEvent =>
      calendarEventId != null && !isImportedFromCalendar;

  Assignment copyWith({
    int? id,
    String? title,
    String? description,
    DateTime? deadline,
    int? subjectId,
    bool clearSubjectId = false,
    bool? isCompleted,
    String? calendarEventId,
    bool clearCalendarEventId = false,
    DateTime? createdAt,
    AssignmentPriority? priority,
    List<SubtaskItem>? subtasks,
    String? syncId,
    int? updatedAtMillis,
  }) {
    return Assignment(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      deadline: deadline ?? this.deadline,
      subjectId: clearSubjectId ? null : (subjectId ?? this.subjectId),
      isCompleted: isCompleted ?? this.isCompleted,
      calendarEventId: clearCalendarEventId
          ? null
          : (calendarEventId ?? this.calendarEventId),
      createdAt: createdAt ?? this.createdAt,
      priority: priority ?? this.priority,
      subtasks: subtasks ?? this.subtasks,
      syncId: syncId ?? this.syncId,
      updatedAtMillis: updatedAtMillis ?? this.updatedAtMillis,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'description': description,
      'deadline_millis': deadline.millisecondsSinceEpoch,
      'subject_id': subjectId,
      'is_completed': isCompleted ? 1 : 0,
      'calendar_event_id': calendarEventId,
      'created_at_millis': createdAt.millisecondsSinceEpoch,
      'priority': priority.dbValue,
      'subtasks_json': jsonEncode(subtasks.map((s) => s.toJson()).toList()),
      'sync_id': syncId,
      'updated_at_millis': updatedAtMillis,
    };
  }

  factory Assignment.fromMap(Map<String, Object?> map) {
    List<SubtaskItem> parsedSubtasks = const [];
    final rawSubtasks = map['subtasks_json'] as String?;
    if (rawSubtasks != null && rawSubtasks.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawSubtasks);
        if (decoded is List) {
          parsedSubtasks = decoded
              .whereType<Map<String, dynamic>>()
              .map(SubtaskItem.fromJson)
              .where((s) => s.title.trim().isNotEmpty)
              .toList();
        }
      } catch (_) {
        parsedSubtasks = const [];
      }
    }

    return Assignment(
      id: map['id'] as int?,
      title: map['title'] as String,
      description: (map['description'] as String?) ?? '',
      deadline: DateTime.fromMillisecondsSinceEpoch(
        map['deadline_millis'] as int,
      ),
      subjectId: map['subject_id'] as int?,
      isCompleted: (map['is_completed'] as int) == 1,
      calendarEventId: map['calendar_event_id'] as String?,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map['created_at_millis'] as int,
      ),
      priority: AssignmentPriority.fromDbValue(map['priority'] as int?),
      subtasks: parsedSubtasks,
      syncId: map['sync_id'] as String?,
      updatedAtMillis: (map['updated_at_millis'] as num?)?.toInt() ?? 0,
    );
  }
}
