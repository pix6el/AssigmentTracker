import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:assignment_tracker/models/app_settings.dart';
import 'package:assignment_tracker/models/assignment.dart';
import 'package:assignment_tracker/models/notification_settings.dart';
import 'package:assignment_tracker/models/subject_tag.dart';
import 'package:assignment_tracker/models/widget_config.dart';
import 'package:assignment_tracker/screens/settings_screen.dart';
import 'package:assignment_tracker/screens/widget_customizer_screen.dart';
import 'package:assignment_tracker/services/home_widget_service.dart';
import 'package:assignment_tracker/services/notification_service.dart';

void main() {
  test('SubjectTag round-trips to and from Map', () {
    const tag = SubjectTag(id: 1, name: 'Physics', colorValue: 0xFF3F51B5);
    final restored = SubjectTag.fromMap(tag.toMap());
    expect(restored.id, 1);
    expect(restored.name, 'Physics');
    expect(restored.colorValue, 0xFF3F51B5);
  });

  test('Assignment round-trips to and from Map and detects overdue', () {
    final pastDeadline = DateTime.now().subtract(const Duration(hours: 2));
    final created = DateTime.now().subtract(const Duration(days: 1));
    final assignment = Assignment(
      id: 7,
      title: 'Lab 3',
      description: 'Submit PDF',
      deadline: pastDeadline,
      subjectId: 1,
      isCompleted: false,
      calendarEventId: '42',
      createdAt: created,
    );

    final restored = Assignment.fromMap(assignment.toMap());
    expect(restored.id, 7);
    expect(restored.title, 'Lab 3');
    expect(restored.description, 'Submit PDF');
    expect(restored.subjectId, 1);
    expect(restored.calendarEventId, '42');
    expect(restored.isOverdue, isTrue);

    final completed = restored.copyWith(isCompleted: true);
    expect(completed.isOverdue, isFalse);
  });

  test('AppSettings round-trips to and from key-value map', () {
    const settings = AppSettings(
      themeMode: ThemeMode.dark,
      calendarMode: CalendarAppMode.inAppOnly,
    );

    final restored = AppSettings.fromKeyValues(settings.toKeyValues());
    expect(restored.themeMode, ThemeMode.dark);
    expect(restored.calendarMode, CalendarAppMode.inAppOnly);
    expect(restored.isInAppCalendarOnly, isTrue);
    expect(restored.calendarSummaryLabel, 'In-App Calendar');
  });

  testWidgets('SettingsScreen allows switching theme and 3 calendar options', (
    tester,
  ) async {
    var current = const AppSettings();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => SettingsScreen(
              settings: current,
              onSettingsChanged: (next) => setState(() => current = next),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to Dark mode
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(current.themeMode, ThemeMode.dark);

    // Switch to Light mode
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(current.themeMode, ThemeMode.light);

    // Select In-App Calendar
    await tester.tap(find.text('In-App Calendar'));
    await tester.pumpAndSettle();
    expect(current.calendarMode, CalendarAppMode.inAppOnly);

    // Select Ask Every Time
    await tester.tap(find.text('Ask Every Time'));
    await tester.pumpAndSettle();
    expect(current.calendarMode, CalendarAppMode.askEveryTime);

    // Select Default Android Calendar
    await tester.tap(find.text('Default Android Calendar'));
    await tester.pumpAndSettle();
    expect(current.calendarMode, CalendarAppMode.defaultAndroid);

    // Open How to Use sheet
    await tester.scrollUntilVisible(find.text('How to Use'), 200);
    await tester.ensureVisible(find.text('How to Use'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('How to Use'));
    await tester.pumpAndSettle();
    expect(find.text('1. Add Assignments'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Got It'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.text('Got It'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Got It'));
    await tester.pumpAndSettle();

    // Open About App dialog
    await tester.scrollUntilVisible(find.text('About App'), 200);
    await tester.ensureVisible(find.text('About App'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('About App'));
    await tester.pumpAndSettle();
    expect(find.text('Version 1.0.0'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
  });

  test('WidgetConfig serializes and HomeWidgetService filters tasks', () {
    const config = WidgetConfig(
      title: 'Math Focus',
      filterMode: WidgetFilterMode.bySubject,
      subjectId: 1,
      maxItems: 3,
      style: WidgetStyle.indigo,
      showSubject: true,
      showDeadline: true,
      showCompleted: false,
    );

    final restored = WidgetConfig.fromKeyValues(config.toKeyValues());
    expect(restored.title, 'Math Focus');
    expect(restored.filterMode, WidgetFilterMode.bySubject);
    expect(restored.subjectId, 1);
    expect(restored.maxItems, 3);
    expect(restored.style, WidgetStyle.indigo);

    final now = DateTime.now();
    final payload = HomeWidgetService.instance.buildPayload(
      assignments: [
        Assignment(
          id: 1,
          title: 'Calculus Problem Set',
          deadline: now.add(const Duration(days: 1)),
          subjectId: 1,
          createdAt: now,
        ),
        Assignment(
          id: 2,
          title: 'Essay Draft',
          deadline: now.add(const Duration(days: 2)),
          subjectId: 2,
          createdAt: now,
        ),
      ],
      tags: const [
        SubjectTag(id: 1, name: 'Mathematics', colorValue: 0xFF3F51B5),
        SubjectTag(id: 2, name: 'English', colorValue: 0xFFFB8C00),
      ],
      settings: AppSettings(widgetConfig: restored),
    );

    expect(payload.title, 'Math Focus');
    expect(payload.resolvedStyle, 'indigo');
    expect(payload.items.length, 1);
    expect(payload.items.first.title, 'Calculus Problem Set');
    expect(payload.items.first.meta, contains('Mathematics'));
  });

  testWidgets('WidgetCustomizerScreen lets user customize title and custom pick', (
    tester,
  ) async {
    var current = const AppSettings();
    final now = DateTime.now();
    final assignments = [
      Assignment(
        id: 10,
        title: 'Biology Lab',
        deadline: now.add(const Duration(days: 1)),
        createdAt: now,
      ),
      Assignment(
        id: 11,
        title: 'History Quiz',
        deadline: now.add(const Duration(days: 2)),
        createdAt: now,
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => WidgetCustomizerScreen(
            settings: current,
            assignments: assignments,
            tags: const [],
            onSettingsChanged: (next) => setState(() => current = next),
            onPinWidget: () async => true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Pick Custom Pick filter and pin one assignment
    final outerList = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Custom Pick'),
      200,
      scrollable: outerList,
    );
    await tester.ensureVisible(find.text('Custom Pick'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom Pick'));
    await tester.pumpAndSettle();
    expect(current.widgetConfig.filterMode, WidgetFilterMode.customPick);

    await tester.scrollUntilVisible(
      find.text('Biology Lab'),
      200,
      scrollable: outerList,
    );
    await tester.ensureVisible(find.text('Biology Lab'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Biology Lab'));
    await tester.pumpAndSettle();
    expect(current.widgetConfig.pinnedAssignmentIds, [10]);

    // Select Transparent widget style
    await tester.scrollUntilVisible(
      find.text('Transparent'),
      200,
      scrollable: outerList,
    );
    await tester.ensureVisible(find.text('Transparent'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Transparent'));
    await tester.pumpAndSettle();
    expect(current.widgetConfig.style, WidgetStyle.transparent);
  });

  test('NotificationSettings defaults to 1 day before and schedules multi-day reminders', () {
    const defaults = NotificationSettings();
    expect(defaults.enabled, isTrue);
    expect(defaults.daysBefore, 1);
    expect(defaults.timesPerDay, 1);

    final now = DateTime(2026, 11, 20, 8, 0);
    final deadline = DateTime(2026, 11, 25, 23, 59);
    final assignments = [
      Assignment(
        id: 5,
        title: 'Physics Report',
        deadline: deadline,
        subjectId: 1,
        createdAt: now,
      ),
    ];
    const tags = [
      SubjectTag(id: 1, name: 'Physics', colorValue: 0xFF3F51B5),
    ];

    // Default: 1 day before, 1x per day -> 1 reminder on Nov 24 at 9:00 AM
    final defaultReminders = NotificationService.instance.buildSchedule(
      assignments: assignments,
      tags: tags,
      settings: defaults,
      now: now,
    );
    expect(defaultReminders.length, 1);
    expect(defaultReminders.first.triggerAt, DateTime(2026, 11, 24, 9, 0));
    expect(defaultReminders.first.title, contains('Due Tomorrow'));

    // Custom: 2 days before, 1x each day -> Nov 23 at 9:00 AM and Nov 24 at 9:00 AM
    const twoDaysOnce = NotificationSettings(
      enabled: true,
      daysBefore: 2,
      timesPerDay: 1,
      notifyHour: 9,
      notifyMinute: 0,
    );
    final restored = NotificationSettings.fromKeyValues(twoDaysOnce.toKeyValues());
    final twoDayReminders = NotificationService.instance.buildSchedule(
      assignments: assignments,
      tags: tags,
      settings: restored,
      now: now,
    );
    expect(twoDayReminders.length, 2);
    expect(twoDayReminders[0].triggerAt, DateTime(2026, 11, 23, 9, 0));
    expect(twoDayReminders[1].triggerAt, DateTime(2026, 11, 24, 9, 0));

    // Custom: 2 days before, 2x each day -> 4 reminders total
    const twoDaysTwice = NotificationSettings(
      enabled: true,
      daysBefore: 2,
      timesPerDay: 2,
      notifyHour: 9,
      notifyMinute: 0,
    );
    final fourReminders = NotificationService.instance.buildSchedule(
      assignments: assignments,
      tags: tags,
      settings: twoDaysTwice,
      now: now,
    );
    expect(fourReminders.length, 4);
  });
}
