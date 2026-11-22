import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../models/app_settings.dart';
import '../models/assignment.dart';
import '../models/subject_tag.dart';
import '../models/widget_config.dart';

class WidgetDisplayItem {
  final String title;
  final String meta;
  final bool isOverdue;
  final bool isCompleted;

  const WidgetDisplayItem({
    required this.title,
    required this.meta,
    required this.isOverdue,
    required this.isCompleted,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'meta': meta,
        'isOverdue': isOverdue,
        'isCompleted': isCompleted,
      };
}

class WidgetPayload {
  final String title;
  final String resolvedStyle;
  final String countLabel;
  final String emptyText;
  final String moreText;
  final List<WidgetDisplayItem> items;

  const WidgetPayload({
    required this.title,
    required this.resolvedStyle,
    required this.countLabel,
    required this.emptyText,
    required this.moreText,
    required this.items,
  });
}

class HomeWidgetService {
  HomeWidgetService._();

  static final HomeWidgetService instance = HomeWidgetService._();
  static const _channel = MethodChannel('com.assignmenttracker/widget');

  String resolveStyleName(
    WidgetStyle style, {
    required ThemeMode appThemeMode,
    required Brightness platformBrightness,
  }) {
    switch (style) {
      case WidgetStyle.light:
        return 'light';
      case WidgetStyle.dark:
        return 'dark';
      case WidgetStyle.indigo:
        return 'indigo';
      case WidgetStyle.transparent:
        return 'transparent';
      case WidgetStyle.matchApp:
        final isDark = appThemeMode == ThemeMode.dark ||
            (appThemeMode == ThemeMode.system &&
                platformBrightness == Brightness.dark);
        return isDark ? 'dark' : 'light';
    }
  }

  String _formatDueShort(DateTime deadline, {required bool isCompleted}) {
    if (isCompleted) return 'Completed';
    final now = DateTime.now();
    final diff = deadline.difference(now);
    final datePart = DateFormat('MMM d, h:mm a').format(deadline);

    if (diff.isNegative) {
      return 'Overdue • $datePart';
    }
    final isToday = deadline.year == now.year &&
        deadline.month == now.month &&
        deadline.day == now.day;
    if (isToday) {
      return 'Today • ${DateFormat('h:mm a').format(deadline)}';
    }
    final tomorrow = now.add(const Duration(days: 1));
    final isTomorrow = deadline.year == tomorrow.year &&
        deadline.month == tomorrow.month &&
        deadline.day == tomorrow.day;
    if (isTomorrow) {
      return 'Tomorrow • ${DateFormat('h:mm a').format(deadline)}';
    }
    return datePart;
  }

  WidgetPayload buildPayload({
    required List<Assignment> assignments,
    required List<SubjectTag> tags,
    required AppSettings settings,
    Brightness platformBrightness = Brightness.light,
  }) {
    final config = settings.widgetConfig;
    final tagById = {
      for (final tag in tags)
        if (tag.id != null) tag.id!: tag,
    };

    final now = DateTime.now();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59);

    final filtered = assignments.where((a) {
      if (!config.showCompleted && a.isCompleted) {
        return false;
      }
      switch (config.filterMode) {
        case WidgetFilterMode.pending:
          return true;
        case WidgetFilterMode.dueToday:
          return !a.deadline.isAfter(endOfToday);
        case WidgetFilterMode.bySubject:
          if (config.subjectId == null) return true;
          return a.subjectId == config.subjectId;
        case WidgetFilterMode.customPick:
          return a.id != null && config.pinnedAssignmentIds.contains(a.id);
      }
    }).toList();

    filtered.sort((a, b) {
      if (a.isCompleted != b.isCompleted) {
        return a.isCompleted ? 1 : -1;
      }
      return a.deadline.compareTo(b.deadline);
    });

    final totalCount = filtered.length;
    final visible = filtered.take(config.maxItems).toList();
    final remaining = totalCount - visible.length;

    final items = visible.map((a) {
      final parts = <String>[];
      final tag = a.subjectId != null ? tagById[a.subjectId!] : null;
      if (config.showSubject && tag != null) {
        parts.add(tag.name);
      }
      if (config.showDeadline) {
        parts.add(_formatDueShort(a.deadline, isCompleted: a.isCompleted));
      }
      return WidgetDisplayItem(
        title: a.title,
        meta: parts.join('  •  '),
        isOverdue: a.isOverdue,
        isCompleted: a.isCompleted,
      );
    }).toList();

    String emptyText;
    switch (config.filterMode) {
      case WidgetFilterMode.customPick:
        emptyText = config.pinnedAssignmentIds.isEmpty
            ? 'No tasks pinned yet. Customize in Settings.'
            : 'All pinned tasks are done!';
      case WidgetFilterMode.dueToday:
        emptyText = 'Nothing due today! Tap to view all.';
      case WidgetFilterMode.bySubject:
        final subjectName = config.subjectId != null
            ? tagById[config.subjectId!]?.name
            : null;
        emptyText = subjectName != null
            ? 'No tasks for $subjectName.'
            : 'All caught up! Tap to add a task.';
      case WidgetFilterMode.pending:
        emptyText = 'All caught up! Tap to add a task.';
    }

    final resolvedStyle = resolveStyleName(
      config.style,
      appThemeMode: settings.themeMode,
      platformBrightness: platformBrightness,
    );

    final title =
        config.title.trim().isEmpty ? 'Upcoming Tasks' : config.title.trim();

    return WidgetPayload(
      title: title,
      resolvedStyle: resolvedStyle,
      countLabel: totalCount == 0
          ? '0'
          : '$totalCount task${totalCount == 1 ? '' : 's'}',
      emptyText: emptyText,
      moreText: remaining > 0 ? '+ $remaining more in app' : '',
      items: items,
    );
  }

  /// Pushes the latest assignments and customization to Android's home screen widget.
  Future<void> syncWidget({
    required List<Assignment> assignments,
    required List<SubjectTag> tags,
    required AppSettings settings,
    Brightness platformBrightness = Brightness.light,
  }) async {
    final payload = buildPayload(
      assignments: assignments,
      tags: tags,
      settings: settings,
      platformBrightness: platformBrightness,
    );

    try {
      await _channel.invokeMethod<bool>(
        'updateWidget',
        {
          'title': payload.title,
          'style': payload.resolvedStyle,
          'countLabel': payload.countLabel,
          'emptyText': payload.emptyText,
          'moreText': payload.moreText,
          'itemsJson': jsonEncode(payload.items.map((e) => e.toJson()).toList()),
        },
      );
    } catch (_) {
      // Ignore on non-Android platforms or during unit tests
    }
  }

  /// Asks Android (8.0+) to pin the widget directly onto the user's home screen.
  Future<bool> requestPinWidget() async {
    try {
      final result = await _channel.invokeMethod<bool>('requestPinWidget');
      return result ?? false;
    } catch (_) {
      return false;
    }
  }
}
