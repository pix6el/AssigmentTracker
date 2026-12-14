import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:assignment_tracker/models/app_settings.dart';
import 'package:assignment_tracker/models/assignment.dart';
import 'package:assignment_tracker/models/notification_settings.dart';
import 'package:assignment_tracker/models/subject_tag.dart';
import 'package:assignment_tracker/models/widget_config.dart';
import 'package:assignment_tracker/screens/assignments_screen.dart';
import 'package:assignment_tracker/screens/classroom_sync_screen.dart';
import 'package:assignment_tracker/screens/cloud_sync_screen.dart';
import 'package:assignment_tracker/screens/settings_screen.dart';
import 'package:assignment_tracker/screens/widget_customizer_screen.dart';
import 'package:assignment_tracker/services/backup_service.dart';
import 'package:assignment_tracker/services/classroom_calendar_service.dart';
import 'package:assignment_tracker/services/cloud_sync_service.dart';
import 'package:assignment_tracker/services/home_widget_service.dart';
import 'package:assignment_tracker/services/notification_service.dart';
import 'package:assignment_tracker/utils/sync_uuid.dart';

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
      colorTheme: AppColorTheme.purple,
      calendarMode: CalendarAppMode.inAppOnly,
    );

    final restored = AppSettings.fromKeyValues(settings.toKeyValues());
    expect(restored.themeMode, ThemeMode.dark);
    expect(restored.colorTheme, AppColorTheme.purple);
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

    // Switch Color Theme to Ocean Blue
    await tester.tap(find.text('Ocean Blue'));
    await tester.pumpAndSettle();
    expect(current.colorTheme, AppColorTheme.blue);

    // Select In-App Calendar
    await tester.scrollUntilVisible(find.text('In-App Calendar'), 200);
    await tester.ensureVisible(find.text('In-App Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('In-App Calendar'));
    await tester.pumpAndSettle();
    expect(current.calendarMode, CalendarAppMode.inAppOnly);

    // Select Ask Every Time
    await tester.scrollUntilVisible(find.text('Ask Every Time'), 200);
    await tester.ensureVisible(find.text('Ask Every Time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ask Every Time'));
    await tester.pumpAndSettle();
    expect(current.calendarMode, CalendarAppMode.askEveryTime);

    // Select Default Android Calendar
    await tester.scrollUntilVisible(find.text('Default Android Calendar'), 200);
    await tester.ensureVisible(find.text('Default Android Calendar'));
    await tester.pumpAndSettle();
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

  test('Assignment priority and subtasks round-trip and compute progress', () {
    final now = DateTime.now();
    final assignment = Assignment(
      id: 9,
      title: 'Final Exam Prep',
      deadline: now.add(const Duration(days: 3)),
      createdAt: now,
      priority: AssignmentPriority.high,
      subtasks: const [
        SubtaskItem(title: 'Chapter 1 review', isDone: true),
        SubtaskItem(title: 'Practice test', isDone: false),
      ],
    );

    final restored = Assignment.fromMap(assignment.toMap());
    expect(restored.priority, AssignmentPriority.high);
    expect(restored.subtasks.length, 2);
    expect(restored.completedSubtasksCount, 1);
    expect(restored.subtaskProgress, 0.5);
  });

  testWidgets('AssignmentsScreen supports search, sort, subtasks, and swipe', (
    tester,
  ) async {
    final now = DateTime.now();
    var items = [
      Assignment(
        id: 1,
        title: 'Low Priority Reading',
        deadline: now.add(const Duration(days: 1)),
        subjectId: 1,
        createdAt: now,
        priority: AssignmentPriority.low,
      ),
      Assignment(
        id: 2,
        title: 'High Priority Exam',
        deadline: now.add(const Duration(days: 5)),
        subjectId: 2,
        createdAt: now,
        priority: AssignmentPriority.high,
        subtasks: const [
          SubtaskItem(title: 'Review formulas', isDone: false),
        ],
      ),
    ];
    const tags = [
      SubjectTag(id: 1, name: 'English', colorValue: 0xFFFB8C00),
      SubjectTag(id: 2, name: 'Exam', colorValue: 0xFFE53935),
    ];

    int? toggledId;
    int? deletedId;
    int? toggledSubtaskIndex;

    // Use a phone-sized tall viewport so the dashboard header + cards fit.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => AssignmentsScreen(
              assignments: items,
              tags: tags,
              onToggleComplete: (a) => toggledId = a.id,
              onEdit: (_) {},
              onDelete: (_) {},
              onSwipeDelete: (a) {
                deletedId = a.id;
                setState(() => items = items.where((x) => x.id != a.id).toList());
              },
              onToggleSubtask: (a, idx) => toggledSubtaskIndex = idx,
              onSyncToCalendar: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Sort by Priority -> High Priority Exam should appear above Low Priority Reading
    await tester.tap(find.text('Due Date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sort by Priority'));
    await tester.pumpAndSettle();
    final highY = tester.getTopLeft(find.text('High Priority Exam')).dy;
    final lowY = tester.getTopLeft(find.text('Low Priority Reading')).dy;
    expect(highY, lessThan(lowY));

    // Expand subtasks and toggle one
    await tester.tap(find.text('Subtasks 0/1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review formulas'));
    await tester.pumpAndSettle();
    expect(toggledSubtaskIndex, 0);

    // Search filters by subtask or title
    await tester.enterText(find.byType(TextField), 'formulas');
    await tester.pumpAndSettle();
    expect(find.text('High Priority Exam'), findsOneWidget);
    expect(find.text('Low Priority Reading'), findsNothing);

    // Clear search
    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();
    expect(find.text('Low Priority Reading'), findsOneWidget);

    // Swipe right to complete
    await tester.drag(find.text('Low Priority Reading'), const Offset(500, 0));
    await tester.pumpAndSettle();
    expect(toggledId, 1);

    // Swipe left to delete
    await tester.drag(find.text('Low Priority Reading'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(deletedId, 1);
  });

  test('BackupData round-trips tags, assignments, subtasks, and settings', () {
    final exportedAt = DateTime(2026, 12, 8, 16, 0);
    final deadline = DateTime(2026, 12, 15, 23, 59);
    final createdAt = DateTime(2026, 12, 1, 10, 0);

    final original = BackupData(
      exportedAt: exportedAt,
      tags: const [
        SubjectTag(id: 1, name: 'Computer Science', colorValue: 0xFF8E24AA),
        SubjectTag(id: 2, name: 'Mathematics', colorValue: 0xFF3F51B5),
      ],
      assignments: [
        Assignment(
          id: 42,
          title: 'Capstone Project',
          description: 'Final submission with slides',
          deadline: deadline,
          subjectId: 1,
          isCompleted: false,
          createdAt: createdAt,
          priority: AssignmentPriority.high,
          subtasks: const [
            SubtaskItem(title: 'Write report', isDone: true),
            SubtaskItem(title: 'Record demo', isDone: false),
          ],
        ),
      ],
      settings: const AppSettings(
        themeMode: ThemeMode.dark,
        calendarMode: CalendarAppMode.inAppOnly,
      ),
    );

    final jsonString = original.toPrettyJsonString();
    final restored = BackupData.fromJsonString(jsonString);

    expect(restored.version, BackupData.currentSchemaVersion);
    expect(restored.tags.length, 2);
    expect(restored.tags.first.name, 'Computer Science');
    expect(restored.tags.first.colorValue, 0xFF8E24AA);
    expect(restored.assignments.length, 1);
    expect(restored.totalSubtasks, 2);

    final restoredAssignment = restored.assignments.first;
    expect(restoredAssignment.title, 'Capstone Project');
    expect(restoredAssignment.description, 'Final submission with slides');
    expect(
      restoredAssignment.deadline.millisecondsSinceEpoch,
      deadline.millisecondsSinceEpoch,
    );
    expect(restoredAssignment.subjectId, 1);
    expect(restored.exportedTagNamesById[1], 'Computer Science');
    expect(restoredAssignment.priority, AssignmentPriority.high);
    expect(restoredAssignment.subtasks.length, 2);
    expect(restoredAssignment.completedSubtasksCount, 1);
    expect(restored.settings?.themeMode, ThemeMode.dark);
    expect(restored.settings?.calendarMode, CalendarAppMode.inAppOnly);
  });

  test('BackupData.fromJsonString rejects invalid JSON and wrong app', () {
    expect(
      () => BackupData.fromJsonString('not-json'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => BackupData.fromJsonString('{"app":"OtherApp","assignments":[]}'),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => BackupData.fromJsonString('{"app":"AssignmentTracker"}'),
      throwsA(isA<FormatException>()),
    );
  });

  testWidgets('SettingsScreen renders Backup & Restore controls and triggers callbacks', (
    tester,
  ) async {
    var exported = false;
    var imported = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsScreen(
            settings: const AppSettings(),
            assignments: [
              Assignment(
                id: 1,
                title: 'Essay',
                deadline: DateTime.now().add(const Duration(days: 2)),
                createdAt: DateTime.now(),
              ),
            ],
            tags: const [
              SubjectTag(id: 1, name: 'English', colorValue: 0xFFFB8C00),
            ],
            onSettingsChanged: (_) {},
            onExportBackup: () async => exported = true,
            onImportBackup: () async => imported = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Export Backup (JSON)'), 200);
    await tester.ensureVisible(find.text('Export Backup (JSON)'));
    await tester.pumpAndSettle();
    expect(find.text('1 assignment • 1 subject'), findsOneWidget);

    await tester.tap(find.text('Export Backup (JSON)'));
    await tester.pumpAndSettle();
    expect(exported, isTrue);

    await tester.scrollUntilVisible(find.text('Restore from Backup'), 200);
    await tester.ensureVisible(find.text('Restore from Backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore from Backup'));
    await tester.pumpAndSettle();
    expect(imported, isTrue);
  });

  test('Assignment distinguishes imported calendar events from app-synced events', () {
    final now = DateTime.now();
    final imported = Assignment(
      title: 'Homework 1',
      deadline: now,
      calendarEventId: 'ext_cal:5:101',
      createdAt: now,
    );
    final appSynced = Assignment(
      title: 'Homework 2',
      deadline: now,
      calendarEventId: '42',
      createdAt: now,
    );
    final localOnly = Assignment(
      title: 'Homework 3',
      deadline: now,
      createdAt: now,
    );

    expect(imported.isImportedFromCalendar, isTrue);
    expect(imported.hasAppSyncedCalendarEvent, isFalse);
    expect(appSynced.isImportedFromCalendar, isFalse);
    expect(appSynced.hasAppSyncedCalendarEvent, isTrue);
    expect(localOnly.isImportedFromCalendar, isFalse);
    expect(localOnly.hasAppSyncedCalendarEvent, isFalse);
  });

  test('AppSettings round-trips classroom sync preferences', () {
    const settings = AppSettings(
      classroomCalendarIds: ['12', '34'],
      classroomSyncPastDays: 30,
      classroomLastSyncMillis: 1700000000000,
    );

    final restored = AppSettings.fromKeyValues(settings.toKeyValues());
    expect(restored.classroomCalendarIds, ['12', '34']);
    expect(restored.classroomSyncPastDays, 30);
    expect(restored.classroomLastSyncMillis, 1700000000000);

    final cleared = settings.copyWith(clearClassroomLastSync: true);
    expect(cleared.classroomLastSyncMillis, isNull);
  });

  test('ClassroomCalendarService helpers clean titles, resolve deadlines, normalize colors, and build source keys', () {
    expect(
      ClassroomCalendarService.cleanEventTitle('Assignment: Algebra Worksheet'),
      'Algebra Worksheet',
    );
    expect(
      ClassroomCalendarService.cleanEventTitle('assignment - Lab Report'),
      'Lab Report',
    );
    expect(
      ClassroomCalendarService.cleanEventTitle('Assignment:   '),
      'Assignment:',
    );

    final utcMidnight = DateTime.utc(2026, 12, 20, 0, 0, 0);
    final allDayResolved = ClassroomCalendarService.resolveEventDeadline(
      utcMidnight.millisecondsSinceEpoch,
      true,
    );
    expect(allDayResolved, DateTime(2026, 12, 20, 23, 59));

    final timedMillis = DateTime(2026, 12, 20, 14, 30).millisecondsSinceEpoch;
    expect(
      ClassroomCalendarService.resolveEventDeadline(timedMillis, false)
          .millisecondsSinceEpoch,
      timedMillis,
    );

    expect(
      ClassroomCalendarService.normalizeColor(0x001E88E5, 'Math'),
      0xFF1E88E5,
    );
    final fallbackA = ClassroomCalendarService.normalizeColor(0, 'Biology');
    final fallbackB = ClassroomCalendarService.normalizeColor(null, ' biology ');
    expect(fallbackA, fallbackB);
    expect(kTagColorPalette.contains(fallbackA), isTrue);

    final events = [
      DeviceCalendarEvent(
        eventId: '10',
        calendarId: '1',
        calendarName: 'Math',
        calendarColorValue: 0xFF3F51B5,
        title: 'Quiz 1',
        description: '',
        beginMillis: timedMillis,
        endMillis: timedMillis,
        allDay: false,
      ),
      DeviceCalendarEvent(
        eventId: '20',
        calendarId: '1',
        calendarName: 'Math',
        calendarColorValue: 0xFF3F51B5,
        title: 'Weekly Reading',
        description: '',
        beginMillis: 1000,
        endMillis: 2000,
        allDay: false,
      ),
      DeviceCalendarEvent(
        eventId: '20',
        calendarId: '1',
        calendarName: 'Math',
        calendarColorValue: 0xFF3F51B5,
        title: 'Weekly Reading',
        description: '',
        beginMillis: 3000,
        endMillis: 4000,
        allDay: false,
      ),
    ];
    final keys = ClassroomCalendarService.buildSourceKeys(events);
    expect(keys, [
      'ext_cal:1:10',
      'ext_cal:1:20:1000',
      'ext_cal:1:20:3000',
    ]);
  });

  testWidgets('SettingsScreen renders Google Classroom Calendar Sync and triggers callback', (
    tester,
  ) async {
    var opened = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsScreen(
            settings: const AppSettings(),
            onSettingsChanged: (_) {},
            onOpenClassroomSync: () => opened = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Google Classroom Calendar Sync'),
      200,
    );
    await tester.ensureVisible(find.text('Google Classroom Calendar Sync'));
    await tester.pumpAndSettle();

    expect(find.text('Google Classroom Calendar Sync'), findsOneWidget);
    await tester.tap(find.text('Google Classroom Calendar Sync'));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
  });

  testWidgets('ClassroomSyncScreen auto-selects Classroom calendars and syncs events', (
    tester,
  ) async {
    var currentSettings = const AppSettings();
    List<String>? syncedCalendarIds;
    int? syncedPastDays;

    const classroomCal = DeviceCalendar(
      id: '101',
      displayName: 'CS 101',
      accountName: 'student@gmail.com',
      ownerAccount: 'classroom_123@group.calendar.google.com',
      colorValue: 0xFF3F51B5,
      isClassroom: true,
      isVisible: true,
    );
    const otherCal = DeviceCalendar(
      id: '202',
      displayName: 'Personal',
      accountName: 'student@gmail.com',
      ownerAccount: 'student@gmail.com',
      colorValue: 0xFF00897B,
      isClassroom: false,
      isVisible: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ClassroomSyncScreen(
          settings: currentSettings,
          onSettingsChanged: (next) => currentSettings = next,
          loadCalendars: ({bool requestPermission = true}) async =>
              const DeviceCalendarsResult(
            status: CalendarFetchStatus.ok,
            calendars: [classroomCal, otherCal],
          ),
          loadEvents: ({
            required List<String> calendarIds,
            int pastDays = 7,
            bool requestPermission = true,
          }) async {
            syncedCalendarIds = calendarIds;
            syncedPastDays = pastDays;
            return DeviceEventsResult(
              status: CalendarFetchStatus.ok,
              events: [
                DeviceCalendarEvent(
                  eventId: '501',
                  calendarId: '101',
                  calendarName: 'CS 101',
                  calendarColorValue: 0xFF3F51B5,
                  title: 'Assignment: Binary Trees Lab',
                  description: 'Submit repo link',
                  beginMillis: DateTime(2026, 12, 22, 23, 59)
                      .millisecondsSinceEpoch,
                  endMillis: DateTime(2026, 12, 22, 23, 59)
                      .millisecondsSinceEpoch,
                  allDay: false,
                ),
              ],
            );
          },
          onImportEvents: (events) async => const ClassroomImportSummary(
            importedCount: 1,
            skippedCount: 0,
            tagsAdded: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('CS 101'), findsOneWidget);
    expect(find.text('Other Device Calendars (1)'), findsOneWidget);
    expect(find.text('Sync Selected Calendars (1)'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Sync Selected Calendars (1)'),
      200,
    );
    await tester.tap(find.text('Sync Selected Calendars (1)'));
    await tester.pumpAndSettle();

    expect(syncedCalendarIds, ['101']);
    expect(syncedPastDays, 7);
    expect(currentSettings.classroomCalendarIds, ['101']);
    expect(currentSettings.classroomLastSyncMillis, isNotNull);
    expect(
      find.text('Imported 1 assignment, 1 subject added'),
      findsOneWidget,
    );
  });

  test('SubjectTag and Assignment round-trip syncId and updatedAtMillis', () {
    const tag = SubjectTag(
      id: 2,
      name: 'Chemistry',
      colorValue: 0xFF00897B,
      syncId: '11111111-2222-4333-8444-555555555555',
      updatedAtMillis: 1700000123456,
    );
    final restoredTag = SubjectTag.fromMap(tag.toMap());
    expect(restoredTag.syncId, '11111111-2222-4333-8444-555555555555');
    expect(restoredTag.updatedAtMillis, 1700000123456);

    final now = DateTime.now();
    final assignment = Assignment(
      id: 9,
      title: 'Titration Lab',
      deadline: now.add(const Duration(days: 2)),
      createdAt: now,
      syncId: 'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
      updatedAtMillis: 1700000999999,
    );
    final restoredAssignment = Assignment.fromMap(assignment.toMap());
    expect(
      restoredAssignment.syncId,
      'aaaaaaaa-bbbb-4ccc-8ddd-eeeeeeeeeeee',
    );
    expect(restoredAssignment.updatedAtMillis, 1700000999999);
  });

  test('AppSettings round-trips cloudLastSyncMillis and clearCloudLastSync', () {
    const settings = AppSettings(cloudLastSyncMillis: 1700000500000);
    final restored = AppSettings.fromKeyValues(settings.toKeyValues());
    expect(restored.cloudLastSyncMillis, 1700000500000);

    final cleared = settings.copyWith(clearCloudLastSync: true);
    expect(cleared.cloudLastSyncMillis, isNull);
  });

  test('generateSyncUuid produces valid unique UUID v4 strings', () {
    final uuidRegex = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    final first = generateSyncUuid();
    final second = generateSyncUuid();
    expect(uuidRegex.hasMatch(first), isTrue);
    expect(uuidRegex.hasMatch(second), isTrue);
    expect(first, isNot(equals(second)));
  });

  testWidgets('SettingsScreen renders Cloud Sync (Phone & PC) and triggers callback', (
    tester,
  ) async {
    var opened = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SettingsScreen(
            settings: const AppSettings(),
            onSettingsChanged: (_) {},
            onOpenCloudSync: () => opened = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Cloud Sync (Phone & PC)'), findsOneWidget);
    await tester.tap(find.text('Cloud Sync (Phone & PC)'));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
  });

  testWidgets('CloudSyncScreen handles Sign In, Create Account, Sync Now, and Sign Out', (
    tester,
  ) async {
    String? signedInEmail;
    var syncCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: CloudSyncScreen(
          isSignedInOverride: false,
          onSignIn: (email, password) async {
            signedInEmail = email;
            return const CloudAuthResult(success: true);
          },
          onSyncNow: () async {
            syncCalled = true;
            return const CloudSyncResult(
              success: true,
              syncedTags: 3,
              syncedAssignments: 5,
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign In'), findsOneWidget);
    expect(find.text('Create Account'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Email'),
      'student@example.com',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'secret123',
    );
    await tester.tap(find.text('Sign In & Sync'));
    await tester.pumpAndSettle();

    expect(signedInEmail, 'student@example.com');
    expect(syncCalled, isTrue);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Sync Now'), findsOneWidget);
    expect(find.text('Sign Out'), findsOneWidget);

    var signedOut = false;
    await tester.pumpWidget(
      MaterialApp(
        home: CloudSyncScreen(
          isSignedInOverride: true,
          userEmailOverride: 'student@example.com',
          lastSyncMillis: 1700000000000,
          onSignOut: () async => signedOut = true,
          onSyncNow: () async => const CloudSyncResult(
            success: true,
            syncedTags: 2,
            syncedAssignments: 4,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sign Out'));
    await tester.pumpAndSettle();
    expect(signedOut, isTrue);
  });
}
