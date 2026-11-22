enum WidgetFilterMode {
  pending,
  dueToday,
  bySubject,
  customPick;

  static WidgetFilterMode fromName(String? value) {
    for (final mode in WidgetFilterMode.values) {
      if (mode.name == value) return mode;
    }
    return WidgetFilterMode.pending;
  }

  String get label {
    switch (this) {
      case WidgetFilterMode.pending:
        return 'Upcoming Tasks';
      case WidgetFilterMode.dueToday:
        return 'Due Today & Overdue';
      case WidgetFilterMode.bySubject:
        return 'By Subject';
      case WidgetFilterMode.customPick:
        return 'Custom Pick';
    }
  }
}

enum WidgetStyle {
  matchApp,
  light,
  dark,
  indigo,
  transparent;

  static WidgetStyle fromName(String? value) {
    for (final style in WidgetStyle.values) {
      if (style.name == value) return style;
    }
    return WidgetStyle.matchApp;
  }

  String get label {
    switch (this) {
      case WidgetStyle.matchApp:
        return 'Match App';
      case WidgetStyle.light:
        return 'Light';
      case WidgetStyle.dark:
        return 'Dark';
      case WidgetStyle.indigo:
        return 'Indigo';
      case WidgetStyle.transparent:
        return 'Transparent';
    }
  }
}

class WidgetConfig {
  final String title;
  final WidgetFilterMode filterMode;
  final int? subjectId;
  final List<int> pinnedAssignmentIds;
  final int maxItems;
  final WidgetStyle style;
  final bool showSubject;
  final bool showDeadline;
  final bool showCompleted;

  const WidgetConfig({
    this.title = 'Upcoming Tasks',
    this.filterMode = WidgetFilterMode.pending,
    this.subjectId,
    this.pinnedAssignmentIds = const [],
    this.maxItems = 5,
    this.style = WidgetStyle.matchApp,
    this.showSubject = true,
    this.showDeadline = true,
    this.showCompleted = false,
  });

  String get summary {
    return '${filterMode.label} • Up to $maxItems • ${style.label}';
  }

  WidgetConfig copyWith({
    String? title,
    WidgetFilterMode? filterMode,
    int? subjectId,
    bool clearSubjectId = false,
    List<int>? pinnedAssignmentIds,
    int? maxItems,
    WidgetStyle? style,
    bool? showSubject,
    bool? showDeadline,
    bool? showCompleted,
  }) {
    return WidgetConfig(
      title: title ?? this.title,
      filterMode: filterMode ?? this.filterMode,
      subjectId: clearSubjectId ? null : (subjectId ?? this.subjectId),
      pinnedAssignmentIds: pinnedAssignmentIds ?? this.pinnedAssignmentIds,
      maxItems: maxItems ?? this.maxItems,
      style: style ?? this.style,
      showSubject: showSubject ?? this.showSubject,
      showDeadline: showDeadline ?? this.showDeadline,
      showCompleted: showCompleted ?? this.showCompleted,
    );
  }

  Map<String, String> toKeyValues() {
    return {
      'widget_title': title,
      'widget_filter_mode': filterMode.name,
      'widget_subject_id': subjectId?.toString() ?? '',
      'widget_pinned_ids': pinnedAssignmentIds.join(','),
      'widget_max_items': maxItems.toString(),
      'widget_style': style.name,
      'widget_show_subject': showSubject ? '1' : '0',
      'widget_show_deadline': showDeadline ? '1' : '0',
      'widget_show_completed': showCompleted ? '1' : '0',
    };
  }

  factory WidgetConfig.fromKeyValues(Map<String, String> values) {
    final pinnedRaw = values['widget_pinned_ids'] ?? '';
    final pinnedIds = pinnedRaw
        .split(',')
        .map((s) => int.tryParse(s.trim()))
        .whereType<int>()
        .toList();

    final parsedMax = int.tryParse(values['widget_max_items'] ?? '') ?? 5;
    final clampedMax = parsedMax.clamp(1, 7);

    final title = (values['widget_title'] ?? '').trim();

    return WidgetConfig(
      title: title.isEmpty ? 'Upcoming Tasks' : title,
      filterMode: WidgetFilterMode.fromName(values['widget_filter_mode']),
      subjectId: int.tryParse(values['widget_subject_id'] ?? ''),
      pinnedAssignmentIds: pinnedIds,
      maxItems: clampedMax,
      style: WidgetStyle.fromName(values['widget_style']),
      showSubject: (values['widget_show_subject'] ?? '1') == '1',
      showDeadline: (values['widget_show_deadline'] ?? '1') == '1',
      showCompleted: (values['widget_show_completed'] ?? '0') == '1',
    );
  }
}
