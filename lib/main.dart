import 'package:flutter/material.dart';

import 'data/database_helper.dart';
import 'models/app_settings.dart';
import 'models/assignment.dart';
import 'models/subject_tag.dart';
import 'screens/assignments_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/tags_screen.dart';
import 'services/calendar_service.dart';
import 'services/home_widget_service.dart';
import 'services/notification_service.dart';
import 'widgets/assignment_form_sheet.dart';
import 'widgets/tag_editor_dialog.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AssignmentTrackerApp());
}

class AssignmentTrackerApp extends StatefulWidget {
  const AssignmentTrackerApp({super.key});

  @override
  State<AssignmentTrackerApp> createState() => _AssignmentTrackerAppState();
}

class _AssignmentTrackerAppState extends State<AssignmentTrackerApp> {
  final _db = DatabaseHelper.instance;
  AppSettings _settings = const AppSettings();

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final loaded = await _db.getAppSettings();
    if (!mounted) return;
    setState(() => _settings = loaded);
  }

  Future<void> _updateSettings(AppSettings updated) async {
    setState(() => _settings = updated);
    await _db.saveAppSettings(updated);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Assignment Tracker',
      debugShowCheckedModeBanner: false,
      themeMode: _settings.themeMode,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF3F51B5),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF3F51B5),
        brightness: Brightness.dark,
      ),
      home: HomeShell(
        settings: _settings,
        onSettingsChanged: _updateSettings,
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChanged;

  const HomeShell({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _db = DatabaseHelper.instance;
  final _calendar = CalendarService.instance;

  int _currentIndex = 0;
  bool _isLoading = true;
  List<SubjectTag> _tags = [];
  List<Assignment> _assignments = [];
  DateTime? _calendarFocusDate;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final tags = await _db.getSubjectTags();
    final assignments = await _db.getAssignments();
    if (!mounted) return;
    setState(() {
      _tags = tags;
      _assignments = assignments;
      _isLoading = false;
    });
    _syncHomeWidget();
  }

  @override
  void didUpdateWidget(covariant HomeShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings && !_isLoading) {
      _syncHomeWidget();
    }
  }

  void _syncHomeWidget() {
    final brightness =
        WidgetsBinding.instance.platformDispatcher.platformBrightness;
    HomeWidgetService.instance.syncWidget(
      assignments: _assignments,
      tags: _tags,
      settings: widget.settings,
      platformBrightness: brightness,
    );
    NotificationService.instance.syncReminders(
      assignments: _assignments,
      tags: _tags,
      settings: widget.settings.notificationSettings,
    );
  }

  SubjectTag? _findTag(int? tagId) {
    if (tagId == null) return null;
    for (final tag in _tags) {
      if (tag.id == tagId) return tag;
    }
    return null;
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<SubjectTag?> _createTagFromData(SubjectTag tag) async {
    try {
      final saved = await _db.insertSubjectTag(tag);
      await _loadData();
      _showSnack('Added subject "${saved.name}"');
      return saved;
    } catch (_) {
      _showSnack('A subject with that name already exists.');
      return null;
    }
  }

  Future<void> _handleAddTag() async {
    final created = await showTagEditorDialog(context, allTags: _tags);
    if (created == null) return;
    await _createTagFromData(created);
  }

  Future<void> _handleEditTag(SubjectTag existing) async {
    final updated = await showTagEditorDialog(
      context,
      existingTag: existing,
      allTags: _tags,
    );
    if (updated == null) return;
    try {
      await _db.updateSubjectTag(updated);
      await _loadData();
      _showSnack('Updated subject "${updated.name}"');
    } catch (_) {
      _showSnack('Could not update subject tag.');
    }
  }

  Future<void> _handleDeleteTag(SubjectTag tag) async {
    final affectedCount =
        _assignments.where((a) => a.subjectId == tag.id).length;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Subject Tag?'),
        content: Text(
          affectedCount > 0
              ? 'Delete "${tag.name}"? $affectedCount assignment${affectedCount == 1 ? '' : 's'} will remain saved without a subject tag.'
              : 'Delete "${tag.name}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || tag.id == null) return;
    await _db.deleteSubjectTag(tag.id!);
    await _loadData();
    _showSnack('Deleted subject "${tag.name}"');
  }

  Future<void> _handleAddAssignment({DateTime? initialDate}) async {
    final result = await showAssignmentFormSheet(
      context,
      initialDate: initialDate,
      tags: _tags,
      onCreateTag: _createTagFromData,
      calendarAppLabel: widget.settings.calendarSummaryLabel,
      isInAppCalendarOnly: widget.settings.isInAppCalendarOnly,
    );
    if (result == null) return;

    var saved = await _db.insertAssignment(result.assignment);
    if (result.syncToCalendar) {
      final tag = _findTag(saved.subjectId);
      final syncResult = await _calendar.upsertDeadlineEvent(
        saved,
        tag,
        settings: widget.settings,
      );
      if (syncResult.status == CalendarSyncStatus.synced &&
          syncResult.eventId != null) {
        saved = saved.copyWith(calendarEventId: syncResult.eventId);
        await _db.updateAssignment(saved);
        _showSnack('Assignment saved & added to Calendar');
      } else if (syncResult.status == CalendarSyncStatus.intentOpened) {
        _showSnack(
          'Assignment saved — finish saving in ${widget.settings.calendarSummaryLabel}',
        );
      } else {
        _showSnack(
          syncResult.message ?? 'Assignment saved (Calendar sync unavailable)',
        );
      }
    } else {
      _showSnack('Assignment saved');
    }

    await _loadData();
  }

  Future<void> _handleEditAssignment(Assignment existing) async {
    final result = await showAssignmentFormSheet(
      context,
      existing: existing,
      tags: _tags,
      onCreateTag: _createTagFromData,
      calendarAppLabel: widget.settings.calendarSummaryLabel,
      isInAppCalendarOnly: widget.settings.isInAppCalendarOnly,
    );
    if (result == null) return;

    var updated = result.assignment;
    if (result.syncToCalendar) {
      final tag = _findTag(updated.subjectId);
      final syncResult = await _calendar.upsertDeadlineEvent(
        updated,
        tag,
        settings: widget.settings,
      );
      if (syncResult.status == CalendarSyncStatus.synced &&
          syncResult.eventId != null) {
        updated = updated.copyWith(calendarEventId: syncResult.eventId);
        _showSnack('Assignment & Calendar event updated');
      } else if (syncResult.status == CalendarSyncStatus.intentOpened) {
        _showSnack(
          'Assignment updated — opened ${widget.settings.calendarSummaryLabel}',
        );
      } else {
        _showSnack(
          syncResult.message ?? 'Assignment updated',
        );
      }
    } else if (existing.calendarEventId != null) {
      // User turned off calendar sync for this assignment
      await _calendar.deleteDeadlineEvent(existing.calendarEventId);
      updated = updated.copyWith(clearCalendarEventId: true);
      _showSnack('Assignment updated & removed from Calendar');
    } else {
      _showSnack('Assignment updated');
    }

    await _db.updateAssignment(updated);
    await _loadData();
  }

  Future<void> _handleToggleComplete(Assignment assignment) async {
    final updated = assignment.copyWith(isCompleted: !assignment.isCompleted);
    await _db.updateAssignment(updated);
    await _loadData();
    _showSnack(
      updated.isCompleted
          ? 'Marked "${updated.title}" completed'
          : 'Marked "${updated.title}" pending',
    );
  }

  Future<void> _handleToggleSubtask(
    Assignment assignment,
    int subtaskIndex,
  ) async {
    if (subtaskIndex < 0 || subtaskIndex >= assignment.subtasks.length) return;
    final nextSubtasks = List<SubtaskItem>.from(assignment.subtasks);
    final current = nextSubtasks[subtaskIndex];
    nextSubtasks[subtaskIndex] = current.copyWith(isDone: !current.isDone);
    final updated = assignment.copyWith(subtasks: nextSubtasks);
    await _db.updateAssignment(updated);
    await _loadData();
  }

  Future<void> _handleQuickDeleteAssignment(Assignment assignment) async {
    if (assignment.id == null) return;
    if (assignment.calendarEventId != null) {
      await _calendar.deleteDeadlineEvent(assignment.calendarEventId);
    }
    await _db.deleteAssignment(assignment.id!);
    await _loadData();

    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text('Deleted "${assignment.title}"'),
          action: SnackBarAction(
            label: 'UNDO',
            onPressed: () async {
              await _db.insertAssignment(assignment);
              await _loadData();
            },
          ),
        ),
      );
  }

  Future<void> _handleDeleteAssignment(Assignment assignment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Assignment?'),
        content: Text(
          assignment.calendarEventId != null
              ? 'Delete "${assignment.title}"? Its synced Calendar event will also be removed.'
              : 'Delete "${assignment.title}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || assignment.id == null) return;
    if (assignment.calendarEventId != null) {
      await _calendar.deleteDeadlineEvent(assignment.calendarEventId);
    }
    await _db.deleteAssignment(assignment.id!);
    await _loadData();
    _showSnack('Deleted "${assignment.title}"');
  }

  Future<void> _handleSyncToCalendar(Assignment assignment) async {
    if (widget.settings.isInAppCalendarOnly) {
      setState(() {
        _calendarFocusDate = assignment.deadline;
        _currentIndex = 1;
      });
      return;
    }

    final tag = _findTag(assignment.subjectId);
    final syncResult = await _calendar.upsertDeadlineEvent(
      assignment,
      tag,
      settings: widget.settings,
    );

    if (syncResult.status == CalendarSyncStatus.synced &&
        syncResult.eventId != null) {
      final updated = assignment.copyWith(calendarEventId: syncResult.eventId);
      await _db.updateAssignment(updated);
      await _loadData();
      _showSnack('Deadline synced to Calendar');
    } else if (syncResult.status == CalendarSyncStatus.intentOpened) {
      _showSnack('Opened in ${widget.settings.calendarSummaryLabel}');
    } else {
      _showSnack(syncResult.message ?? 'Could not sync to Calendar app');
    }
  }

  Widget? _buildFab() {
    if (_currentIndex == 3) return null;
    if (_currentIndex == 2) {
      return FloatingActionButton.extended(
        onPressed: _handleAddTag,
        icon: const Icon(Icons.add),
        label: const Text('Add Subject'),
      );
    }
    return FloatingActionButton.extended(
      onPressed: () => _handleAddAssignment(),
      icon: const Icon(Icons.add),
      label: const Text('Add Assignment'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Assignments', 'Calendar', 'Subjects', 'Settings'];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          titles[_currentIndex],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Tooltip(
              message: '100% Offline — stored locally on your device',
              child: Chip(
                avatar: const Icon(Icons.offline_pin_outlined, size: 16),
                label: const Text('Offline'),
                visualDensity: VisualDensity.compact,
                side: BorderSide.none,
                backgroundColor:
                    Theme.of(context).colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _currentIndex,
              children: [
                AssignmentsScreen(
                  assignments: _assignments,
                  tags: _tags,
                  onToggleComplete: _handleToggleComplete,
                  onEdit: _handleEditAssignment,
                  onDelete: _handleDeleteAssignment,
                  onSwipeDelete: _handleQuickDeleteAssignment,
                  onToggleSubtask: _handleToggleSubtask,
                  onSyncToCalendar: _handleSyncToCalendar,
                  isInAppCalendarOnly: widget.settings.isInAppCalendarOnly,
                ),
                CalendarScreen(
                  assignments: _assignments,
                  tags: _tags,
                  onAddForDate: (date) => _handleAddAssignment(initialDate: date),
                  onToggleComplete: _handleToggleComplete,
                  onEdit: _handleEditAssignment,
                  onDelete: _handleDeleteAssignment,
                  onSwipeDelete: _handleQuickDeleteAssignment,
                  onToggleSubtask: _handleToggleSubtask,
                  onSyncToCalendar: _handleSyncToCalendar,
                  isInAppCalendarOnly: widget.settings.isInAppCalendarOnly,
                  focusDate: _calendarFocusDate,
                ),
                TagsScreen(
                  tags: _tags,
                  assignments: _assignments,
                  onAddTag: _handleAddTag,
                  onEditTag: _handleEditTag,
                  onDeleteTag: _handleDeleteTag,
                ),
                SettingsScreen(
                  settings: widget.settings,
                  assignments: _assignments,
                  tags: _tags,
                  onSettingsChanged: widget.onSettingsChanged,
                ),
              ],
            ),
      floatingActionButton: _buildFab(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Assignments',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Calendar',
          ),
          NavigationDestination(
            icon: Icon(Icons.label_outline),
            selectedIcon: Icon(Icons.label),
            label: 'Subjects',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}
