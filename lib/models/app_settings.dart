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
    return CalendarAppMode.defaultAndroid;
  }
}

class AppSettings {
  final ThemeMode themeMode;
  final CalendarAppMode calendarMode;
  final WidgetConfig widgetConfig;
  final NotificationSettings notificationSettings;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.calendarMode = CalendarAppMode.defaultAndroid,
    this.widgetConfig = const WidgetConfig(),
    this.notificationSettings = const NotificationSettings(),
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
    CalendarAppMode? calendarMode,
    WidgetConfig? widgetConfig,
    NotificationSettings? notificationSettings,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      calendarMode: calendarMode ?? this.calendarMode,
      widgetConfig: widgetConfig ?? this.widgetConfig,
      notificationSettings: notificationSettings ?? this.notificationSettings,
    );
  }

  Map<String, String> toKeyValues() {
    return {
      'theme_mode': themeMode.name,
      'calendar_mode': calendarMode.name,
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

    return AppSettings(
      themeMode: themeMode,
      calendarMode: CalendarAppMode.fromName(values['calendar_mode']),
      widgetConfig: WidgetConfig.fromKeyValues(values),
      notificationSettings: NotificationSettings.fromKeyValues(values),
    );
  }
}
