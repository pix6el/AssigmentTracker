class Assignment {
  final int? id;
  final String title;
  final String description;
  final DateTime deadline;
  final int? subjectId;
  final bool isCompleted;
  final String? calendarEventId;
  final DateTime createdAt;

  const Assignment({
    this.id,
    required this.title,
    this.description = '',
    required this.deadline,
    this.subjectId,
    this.isCompleted = false,
    this.calendarEventId,
    required this.createdAt,
  });

  bool get isOverdue => !isCompleted && deadline.isBefore(DateTime.now());

  bool get isDueSoon {
    if (isCompleted || isOverdue) return false;
    final diff = deadline.difference(DateTime.now());
    return diff.inHours <= 48;
  }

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
    };
  }

  factory Assignment.fromMap(Map<String, Object?> map) {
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
    );
  }
}
