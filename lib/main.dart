import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'data/database_helper.dart';
import 'models/app_settings.dart';
import 'models/assignment.dart';
import 'models/subject_tag.dart';
import 'screens/assignments_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/classroom_sync_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/tags_screen.dart';
import 'services/backup_service.dart';
import 'services/calendar_service.dart';
import 'services/classroom_calendar_service.dart';
import 'services/home_widget_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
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
      theme: AppTheme.light(_settings.colorTheme),
      darkTheme: AppTheme.dark(_settings.colorTheme),
      home: HomeShell(
        settings: _settings,
        onSettingsChanged: _updateSettings,
        onReloadSettings: _loadSettings,
      ),
    );
  }
}

class HomeShell extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChanged;
  final Future<void> Function() onReloadSettings;

  const HomeShell({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
    required this.onReloadSettings,
  });

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _db = DatabaseHelper.instance;
  final _calendar = CalendarService.instance;

  int _currentIndex = 0;
  bool _isLoading = true;
  bool _isSyncingClassroom = false;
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
    } else if (existing.hasAppSyncedCalendarEvent) {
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
    if (assignment.hasAppSyncedCalendarEvent) {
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
          assignment.hasAppSyncedCalendarEvent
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
    if (assignment.hasAppSyncedCalendarEvent) {
      await _calendar.deleteDeadlineEvent(assignment.calendarEventId);
    }
    await _db.deleteAssignment(assignment.id!);
    await _loadData();
    _showSnack('Deleted "${assignment.title}"');
  }

  Future<void> _handleExportBackup() async {
    final result = await BackupService.instance.exportToFile(
      tags: _tags,
      assignments: _assignments,
      settings: widget.settings,
    );
    if (!mounted) return;
    switch (result.status) {
      case BackupFileStatus.success:
        _showSnack('Backup saved as "${result.fileName}"');
        break;
      case BackupFileStatus.cancelled:
        break;
      case BackupFileStatus.error:
        _showSnack(result.errorMessage ?? 'Could not export backup.');
        break;
    }
  }

  Future<void> _handleImportBackup() async {
    final pickResult = await BackupService.instance.pickBackupFile();
    if (!mounted) return;
    if (pickResult.status == BackupFileStatus.cancelled) return;
    if (pickResult.status == BackupFileStatus.error ||
        pickResult.content == null) {
      _showSnack(pickResult.errorMessage ?? 'Could not read backup file.');
      return;
    }

    final BackupData backup;
    try {
      backup = BackupData.fromJsonString(pickResult.content!);
    } on FormatException catch (e) {
      _showSnack(e.message);
      return;
    } catch (_) {
      _showSnack('Invalid backup file.');
      return;
    }

    var selectedMode = RestoreMode.merge;
    var restoreSettings = false;
    final dateLabel = DateFormat('MMM d, y • h:mm a').format(backup.exportedAt);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Restore Backup'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (pickResult.fileName != null)
                    Text(
                      pickResult.fileName!,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  Text(
                    'Exported $dateLabel',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.6,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${backup.assignments.length} assignment${backup.assignments.length == 1 ? '' : 's'}'
                      '${backup.totalSubtasks > 0 ? ' (${backup.totalSubtasks} subtask${backup.totalSubtasks == 1 ? '' : 's'})' : ''}'
                      ' • ${backup.tags.length} subject${backup.tags.length == 1 ? '' : 's'}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Restore Mode',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<RestoreMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment<RestoreMode>(
                          value: RestoreMode.merge,
                          label: Text('Merge'),
                        ),
                        ButtonSegment<RestoreMode>(
                          value: RestoreMode.replace,
                          label: Text('Replace All'),
                        ),
                      ],
                      selected: {selectedMode},
                      onSelectionChanged: (sel) {
                        if (sel.isNotEmpty) {
                          setDialogState(() => selectedMode = sel.first);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    selectedMode == RestoreMode.merge
                        ? 'Keeps your current assignments and adds missing ones from the backup (exact duplicates are skipped).'
                        : 'Deletes all current assignments and subjects on this device and replaces them with the backup.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: selectedMode == RestoreMode.replace
                          ? colorScheme.error
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (backup.settings != null) ...[
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: const Text('Also restore app settings'),
                      subtitle: const Text(
                        'Theme, calendar mode, widget & notifications',
                      ),
                      value: restoreSettings,
                      onChanged: (v) {
                        setDialogState(() => restoreSettings = v ?? false);
                      },
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: selectedMode == RestoreMode.replace
                    ? FilledButton.styleFrom(
                        backgroundColor: colorScheme.error,
                        foregroundColor: colorScheme.onError,
                      )
                    : null,
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(
                  selectedMode == RestoreMode.replace
                      ? 'Replace All'
                      : 'Restore',
                ),
              ),
            ],
          ),
        );
      },
    );

    if (confirmed != true || !mounted) return;

    final summary = await _db.restoreFromBackup(
      backup,
      mode: selectedMode,
      restoreSettings: restoreSettings,
    );
    if (summary.settingsRestored) {
      await widget.onReloadSettings();
    }
    await _loadData();

    final skippedNote = summary.duplicatesSkipped > 0
        ? ' (${summary.duplicatesSkipped} duplicate${summary.duplicatesSkipped == 1 ? '' : 's'} skipped)'
        : '';
    _showSnack(
      'Restored ${summary.assignmentsImported} assignment${summary.assignmentsImported == 1 ? '' : 's'} '
      'and ${summary.tagsAdded} subject${summary.tagsAdded == 1 ? '' : 's'}$skippedNote',
    );
  }

  Future<ClassroomImportSummary> _handleImportCalendarEvents(
    List<DeviceCalendarEvent> events,
  ) async {
    final summary = await _db.importCalendarEvents(events);
    await _loadData();
    return summary;
  }

  Future<void> _handleOpenClassroomSync() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ClassroomSyncScreen(
          settings: widget.settings,
          onSettingsChanged: widget.onSettingsChanged,
          onImportEvents: _handleImportCalendarEvents,
        ),
      ),
    );
  }

  Future<void> _handleQuickClassroomSync() async {
    if (_isSyncingClassroom) return;
    if (widget.settings.classroomCalendarIds.isEmpty) {
      await _handleOpenClassroomSync();
      return;
    }

    setState(() => _isSyncingClassroom = true);
    final result = await ClassroomCalendarService.instance.getEventsForCalendars(
      calendarIds: widget.settings.classroomCalendarIds,
      pastDays: widget.settings.classroomSyncPastDays,
      requestPermission: true,
    );
    if (!mounted) return;

    if (result.status != CalendarFetchStatus.ok) {
      setState(() => _isSyncingClassroom = false);
      _showSnack(result.errorMessage ?? 'Could not sync Classroom calendar.');
      return;
    }

    final summary = await _handleImportCalendarEvents(result.events);
    if (!mounted) return;

    widget.onSettingsChanged(
      widget.settings.copyWith(
        classroomLastSyncMillis: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    setState(() => _isSyncingClassroom = false);

    if (summary.importedCount == 0) {
      _showSnack('Classroom sync up to date — no new assignments.');
    } else {
      final tagsNote = summary.tagsAdded > 0
          ? ', ${summary.tagsAdded} subject${summary.tagsAdded == 1 ? '' : 's'} added'
          : '';
      _showSnack(
        'Synced ${summary.importedCount} new assignment${summary.importedCount == 1 ? '' : 's'}$tagsNote',
      );
    }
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
      extendBody: true,
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Tooltip(
              message: 'How to Use',
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => SettingsScreen.showHowToUseSheet(context),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/images/app_logo.png',
                    width: 34,
                    height: 34,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox(width: 34),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(titles[_currentIndex]),
          ],
        ),
        actions: [
          if ((_currentIndex == 0 || _currentIndex == 1) &&
              widget.settings.classroomCalendarIds.isNotEmpty)
            IconButton(
              tooltip: 'Sync Google Classroom Calendar',
              onPressed: _isSyncingClassroom ? null : _handleQuickClassroomSync,
              icon: _isSyncingClassroom
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync_rounded),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Tooltip(
              message: '100% Offline — stored locally on your device',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.offline_pin_rounded,
                      size: 15,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Offline',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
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
                  colorTheme: widget.settings.colorTheme,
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
                  onExportBackup: _handleExportBackup,
                  onImportBackup: _handleImportBackup,
                  onOpenClassroomSync: _handleOpenClassroomSync,
                ),
              ],
            ),
      floatingActionButton: _buildFab(),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
          child: Builder(
            builder: (context) {
              final isDark = Theme.of(context).brightness == Brightness.dark;
              return Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
                      blurRadius: 20,
                      blurStyle: BlurStyle.outer,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: isDark
                              ? [
                                  Colors.white.withValues(alpha: 0.12),
                                  Colors.white.withValues(alpha: 0.05),
                                ]
                              : [
                                  Colors.white.withValues(alpha: 0.48),
                                  Colors.white.withValues(alpha: 0.26),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.18)
                              : Colors.white.withValues(alpha: 0.75),
                          width: 1.2,
                        ),
                      ),
                      child: NavigationBar(
                        height: 58,
                        backgroundColor: Colors.transparent,
                        surfaceTintColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        elevation: 0,
                        labelBehavior:
                            NavigationDestinationLabelBehavior.alwaysHide,
                        selectedIndex: _currentIndex,
                        onDestinationSelected: (index) =>
                            setState(() => _currentIndex = index),
                        destinations: const [
                          NavigationDestination(
                            icon: Icon(Icons.assignment_outlined, size: 25),
                            selectedIcon:
                                Icon(Icons.assignment_rounded, size: 25),
                            label: 'Assignments',
                            tooltip: 'Assignments',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.calendar_month_outlined, size: 25),
                            selectedIcon:
                                Icon(Icons.calendar_month_rounded, size: 25),
                            label: 'Calendar',
                            tooltip: 'Calendar',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.menu_book_outlined, size: 25),
                            selectedIcon:
                                Icon(Icons.menu_book_rounded, size: 25),
                            label: 'Subjects',
                            tooltip: 'Subjects',
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.settings_outlined, size: 25),
                            selectedIcon:
                                Icon(Icons.settings_rounded, size: 25),
                            label: 'Settings',
                            tooltip: 'Settings',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
