import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'data/database_helper.dart';
import 'models/app_settings.dart';
import 'models/assignment.dart';
import 'models/subject_tag.dart';
import 'screens/assignments_screen.dart';
import 'screens/calendar_screen.dart';
import 'screens/classroom_sync_screen.dart';
import 'screens/cloud_sync_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/tags_screen.dart';
import 'services/backup_service.dart';
import 'services/calendar_service.dart';
import 'services/classroom_calendar_service.dart';
import 'services/cloud_sync_service.dart';
import 'services/home_widget_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';
import 'widgets/assignment_form_sheet.dart';
import 'widgets/tag_editor_dialog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await CloudSyncService.instance.initialize();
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
    final prev = _settings;
    setState(() => _settings = updated);
    await _db.saveAppSettings(updated);
    if (prev.themeMode != updated.themeMode ||
        prev.colorTheme != updated.colorTheme) {
      unawaited(CloudSyncService.instance.pushAppearanceSettings(updated));
    }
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

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  final _db = DatabaseHelper.instance;
  final _calendar = CalendarService.instance;

  int _currentIndex = 0;
  bool _isLoading = true;
  bool _isSyncingClassroom = false;
  bool _isSyncingCloud = false;
  bool _webBannerDismissed = false;
  StreamSubscription<AuthState>? _authSub;
  List<SubjectTag> _tags = [];
  List<Assignment> _assignments = [];
  DateTime? _calendarFocusDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _setupCloudSync();
    _loadData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _authSub?.cancel();
    CloudSyncService.instance.stopRealtime();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        CloudSyncService.instance.isSignedIn) {
      unawaited(_triggerCloudSync(silent: true));
    }
  }

  void _setupCloudSync() {
    final stream = CloudSyncService.instance.authStateChanges;
    if (stream != null) {
      _authSub = stream.listen((authState) {
        if (authState.session != null) {
          CloudSyncService.instance.startRealtime(
            onRemoteChange: () => unawaited(_triggerCloudSync(silent: true)),
          );
          if (authState.event == AuthChangeEvent.signedIn) {
            unawaited(_triggerCloudSync(silent: true));
          }
        } else {
          CloudSyncService.instance.stopRealtime();
        }
        if (mounted) setState(() {});
      });
    }

    if (CloudSyncService.instance.isSignedIn) {
      CloudSyncService.instance.startRealtime(
        onRemoteChange: () => unawaited(_triggerCloudSync(silent: true)),
      );
      unawaited(_triggerCloudSync(silent: true));
    }
  }

  Future<void> _triggerCloudSync({bool silent = false}) async {
    if (!CloudSyncService.instance.isSignedIn || _isSyncingCloud) return;
    if (mounted) setState(() => _isSyncingCloud = true);

    final result = await CloudSyncService.instance.syncNow();
    if (!mounted) return;

    setState(() => _isSyncingCloud = false);
    if (result.success) {
      await _loadData();
      await widget.onReloadSettings();
      if (!silent) {
        _showSnack(
          'Synced ${result.syncedAssignments} assignment${result.syncedAssignments == 1 ? '' : 's'}',
        );
      }
    } else if (!silent) {
      _showSnack(result.message ?? 'Cloud sync failed.');
    }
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
    if (kIsWeb) return;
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
      unawaited(_triggerCloudSync(silent: true));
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
      unawaited(_triggerCloudSync(silent: true));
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
    unawaited(_triggerCloudSync(silent: true));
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
    unawaited(_triggerCloudSync(silent: true));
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
    unawaited(_triggerCloudSync(silent: true));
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
    unawaited(_triggerCloudSync(silent: true));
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
    unawaited(_triggerCloudSync(silent: true));
  }

  Future<void> _handleQuickDeleteAssignment(Assignment assignment) async {
    if (assignment.id == null) return;
    if (assignment.hasAppSyncedCalendarEvent) {
      await _calendar.deleteDeadlineEvent(assignment.calendarEventId);
    }
    await _db.deleteAssignment(assignment.id!);
    await _loadData();
    unawaited(_triggerCloudSync(silent: true));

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
              if (assignment.syncId != null && assignment.syncId!.isNotEmpty) {
                await _db.clearPendingDeletions([
                  SyncDeletionRecord(
                    entityType: 'assignment',
                    syncId: assignment.syncId!,
                    deletedAtMillis: 0,
                  ),
                ]);
              }
              await _db.insertAssignment(
                assignment.copyWith(
                  updatedAtMillis: DateTime.now().millisecondsSinceEpoch,
                ),
              );
              await _loadData();
              unawaited(_triggerCloudSync(silent: true));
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
    unawaited(_triggerCloudSync(silent: true));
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
    unawaited(_triggerCloudSync(silent: true));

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
    if (summary.importedCount > 0 || summary.tagsAdded > 0) {
      unawaited(_triggerCloudSync(silent: true));
    }
    return summary;
  }

  Future<void> _handleOpenCloudSync() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CloudSyncScreen(
          lastSyncMillis: widget.settings.cloudLastSyncMillis,
          onSyncCompleted: () async {
            await _loadData();
            await widget.onReloadSettings();
          },
        ),
      ),
    );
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

  Widget _buildCloudStatusPill(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSignedIn = CloudSyncService.instance.isSignedIn;

    final String label;
    final String tooltip;
    final IconData icon;
    if (isSignedIn) {
      label = _isSyncingCloud ? 'Syncing' : 'Synced';
      tooltip = 'Cloud Sync connected — tap to sync now';
      icon = Icons.cloud_done_outlined;
    } else if (kIsWeb) {
      label = 'Sign In';
      tooltip = 'Sign in to sync assignments with your phone';
      icon = Icons.cloud_outlined;
    } else {
      label = 'Offline';
      tooltip = 'Offline mode — tap to set up Cloud Sync';
      icon = Icons.offline_pin_rounded;
    }

    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: isSignedIn
              ? (_isSyncingCloud ? null : () => _triggerCloudSync(silent: false))
              : _handleOpenCloudSync,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isSignedIn && _isSyncingCloud)
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colorScheme.primary,
                    ),
                  )
                else
                  Icon(icon, size: 15, color: colorScheme.primary),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Assignments', 'Calendar', 'Subjects', 'Settings'];
    final isWide = MediaQuery.sizeOf(context).width >= 760;
    final showWebSignInBanner =
        kIsWeb && !CloudSyncService.instance.isSignedIn && !_webBannerDismissed;

    final indexedContent = IndexedStack(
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
          onOpenCloudSync: _handleOpenCloudSync,
          cloudUserEmail: CloudSyncService.instance.currentUserEmail,
        ),
      ],
    );

    final mainContent = showWebSignInBanner
        ? Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                child: Material(
                  color: Theme.of(context)
                      .colorScheme
                      .primaryContainer
                      .withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.cloud_sync_outlined,
                          size: 20,
                          color: Theme.of(context).colorScheme.onPrimaryContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Sign in to sync your assignments with your Android phone.',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onPrimaryContainer,
                                  fontWeight: FontWeight.w500,
                                ),
                          ),
                        ),
                        TextButton(
                          onPressed: _handleOpenCloudSync,
                          child: const Text('Sign In'),
                        ),
                        IconButton(
                          tooltip: 'Dismiss',
                          visualDensity: VisualDensity.compact,
                          onPressed: () =>
                              setState(() => _webBannerDismissed = true),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(child: indexedContent),
            ],
          )
        : indexedContent;

    return Scaffold(
      extendBody: !isWide,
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
          if (!kIsWeb &&
              (_currentIndex == 0 || _currentIndex == 1) &&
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
          _buildCloudStatusPill(context),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : isWide
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _currentIndex,
                      onDestinationSelected: (index) =>
                          setState(() => _currentIndex = index),
                      labelType: NavigationRailLabelType.all,
                      destinations: const [
                        NavigationRailDestination(
                          icon: Icon(Icons.assignment_outlined),
                          selectedIcon: Icon(Icons.assignment_rounded),
                          label: Text('Assignments'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.calendar_month_outlined),
                          selectedIcon: Icon(Icons.calendar_month_rounded),
                          label: Text('Calendar'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.menu_book_outlined),
                          selectedIcon: Icon(Icons.menu_book_rounded),
                          label: Text('Subjects'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.settings_outlined),
                          selectedIcon: Icon(Icons.settings_rounded),
                          label: Text('Settings'),
                        ),
                      ],
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 960),
                          child: mainContent,
                        ),
                      ),
                    ),
                  ],
                )
              : mainContent,
      floatingActionButton: _buildFab(),
      bottomNavigationBar: isWide
          ? null
          : SafeArea(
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
