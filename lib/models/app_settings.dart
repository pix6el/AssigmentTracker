import 'package:flutter/material.dart';

import 'notification_settings.dart';
import 'widget_config.dart';

enum CalendarAppMode {
  inAppOnly,
  defaultAndroid,
  askEveryTime;

  static CalendarAppMode fromName(String? value) {
    for (final mode in CalendarAppMode.values) {
      if (mode.name == value) return mode;
    }
    return CalendarAppMode.inAppOnly;
  }
}

enum AppColorTheme {
  teal('AT Teal', Color(0xFF14897B), Color(0xFF20B2A0), Color(0xFF121D33)),
  indigo('Indigo', Color(0xFF3949AB), Color(0xFF5C6BC0), Color(0xFF1A237E)),
  blue('Ocean Blue', Color(0xFF1565C0), Color(0xFF42A5F5), Color(0xFF0D2B52)),
  purple('Purple', Color(0xFF7B1FA2), Color(0xFFBA68C8), Color(0xFF2D123D)),
  rose('Rose', Color(0xFFC2185B), Color(0xFFF06292), Color(0xFF3E1024)),
  amber('Amber', Color(0xFFE65100), Color(0xFFFFA726), Color(0xFF3B1A06)),
  emerald('Emerald', Color(0xFF2E7D32), Color(0xFF66BB6A), Color(0xFF0F2E14));

  final String label;
  final Color lightPrimary;
  final Color darkPrimary;
  final Color heroBase;

  const AppColorTheme(
    this.label,
    this.lightPrimary,
    this.darkPrimary,
    this.heroBase,
  );

  static AppColorTheme fromName(String? value) {
    for (final theme in AppColorTheme.values) {
      if (theme.name == value) return theme;
    }
    return AppColorTheme.teal;
  }
}

class AppSettings {
  final ThemeMode themeMode;
  final AppColorTheme colorTheme;
  final CalendarAppMode calendarMode;
  final WidgetConfig widgetConfig;
  final NotificationSettings notificationSettings;
  final List<String> classroomCalendarIds;
  final int classroomSyncPastDays;
  final int? classroomLastSyncMillis;
  final int? cloudLastSyncMillis;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.colorTheme = AppColorTheme.teal,
    this.calendarMode = CalendarAppMode.inAppOnly,
    this.widgetConfig = const WidgetConfig(),
    this.notificationSettings = const NotificationSettings(),
    this.classroomCalendarIds = const [],
    this.classroomSyncPastDays = 7,
    this.classroomLastSyncMillis,
    this.cloudLastSyncMillis,
  });

  bool get isInAppCalendarOnly => calendarMode == CalendarAppMode.inAppOnly;

  String get calendarSummaryLabel {
    switch (calendarMode) {
      case CalendarAppMode.inAppOnly:
        return 'In-App Calendar';
      case CalendarAppMode.defaultAndroid:
        return 'Default Android Calendar';
      case CalendarAppMode.askEveryTime:
        return 'Ask Every Time';
    }
  }

  AppSettings copyWith({
    ThemeMode? themeMode,
    AppColorTheme? colorTheme,
    CalendarAppMode? calendarMode,
    WidgetConfig? widgetConfig,
    NotificationSettings? notificationSettings,
    List<String>? classroomCalendarIds,
    int? classroomSyncPastDays,
    int? classroomLastSyncMillis,
    bool clearClassroomLastSync = false,
    int? cloudLastSyncMillis,
    bool clearCloudLastSync = false,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      colorTheme: colorTheme ?? this.colorTheme,
      calendarMode: calendarMode ?? this.calendarMode,
      widgetConfig: widgetConfig ?? this.widgetConfig,
      notificationSettings: notificationSettings ?? this.notificationSettings,
      classroomCalendarIds: classroomCalendarIds ?? this.classroomCalendarIds,
      classroomSyncPastDays:
          classroomSyncPastDays ?? this.classroomSyncPastDays,
      classroomLastSyncMillis: clearClassroomLastSync
          ? null
          : (classroomLastSyncMillis ?? this.classroomLastSyncMillis),
      cloudLastSyncMillis: clearCloudLastSync
          ? null
          : (cloudLastSyncMillis ?? this.cloudLastSyncMillis),
    );
  }

  Map<String, String> toKeyValues() {
    return {
      'theme_mode': themeMode.name,
      'color_theme': colorTheme.name,
      'calendar_mode': calendarMode.name,
      'classroom_calendar_ids': classroomCalendarIds.join(','),
      'classroom_sync_past_days': classroomSyncPastDays.toString(),
      if (classroomLastSyncMillis != null)
        'classroom_last_sync_millis': classroomLastSyncMillis.toString(),
      if (cloudLastSyncMillis != null)
        'cloud_last_sync_millis': cloudLastSyncMillis.toString(),
      ...widgetConfig.toKeyValues(),
      ...notificationSettings.toKeyValues(),
    };
  }

  factory AppSettings.fromKeyValues(Map<String, String> values) {
    final themeModeStr = values['theme_mode'];
    final themeMode = switch (themeModeStr) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    final rawCalendarIds = values['classroom_calendar_ids'] ?? '';
    final parsedCalendarIds = rawCalendarIds
        .split(',')
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList();

    final rawPastDays = int.tryParse(values['classroom_sync_past_days'] ?? '');
    final parsedPastDays = (rawPastDays == 0 || rawPastDays == 7 || rawPastDays == 30)
        ? rawPastDays!
        : 7;

    final parsedLastSync = int.tryParse(
      values['classroom_last_sync_millis'] ?? '',
    );
    final parsedCloudLastSync = int.tryParse(
      values['cloud_last_sync_millis'] ?? '',
    );

    return AppSettings(
      themeMode: themeMode,
      colorTheme: AppColorTheme.fromName(values['color_theme']),
      calendarMode: CalendarAppMode.fromName(values['calendar_mode']),
      widgetConfig: WidgetConfig.fromKeyValues(values),
      notificationSettings: NotificationSettings.fromKeyValues(values),
      classroomCalendarIds: parsedCalendarIds,
      classroomSyncPastDays: parsedPastDays,
      classroomLastSyncMillis: parsedLastSync,
      cloudLastSyncMillis: parsedCloudLastSync,
    );
  }
}
