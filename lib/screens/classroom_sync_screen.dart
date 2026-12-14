import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/app_settings.dart';
import '../services/classroom_calendar_service.dart';

class ClassroomSyncScreen extends StatefulWidget {
  final AppSettings settings;
  final ValueChanged<AppSettings> onSettingsChanged;
  final Future<ClassroomImportSummary> Function(
    List<DeviceCalendarEvent> events,
  ) onImportEvents;
  final Future<DeviceCalendarsResult> Function({bool requestPermission})?
      loadCalendars;
  final Future<DeviceEventsResult> Function({
    required List<String> calendarIds,
    int pastDays,
    bool requestPermission,
  })? loadEvents;

  const ClassroomSyncScreen({
    super.key,
    required this.settings,
    required this.onSettingsChanged,
    required this.onImportEvents,
    this.loadCalendars,
    this.loadEvents,
  });

  @override
  State<ClassroomSyncScreen> createState() => _ClassroomSyncScreenState();
}

class _ClassroomSyncScreenState extends State<ClassroomSyncScreen> {
  List<DeviceCalendar> _calendars = [];
  late Set<String> _selectedIds;
  late int _pastDays;
  int? _lastSyncMillis;
  bool _isLoading = true;
  bool _isSyncing = false;
  CalendarFetchStatus _fetchStatus = CalendarFetchStatus.ok;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedIds = Set<String>.from(widget.settings.classroomCalendarIds);
    _pastDays = widget.settings.classroomSyncPastDays;
    _lastSyncMillis = widget.settings.classroomLastSyncMillis;
    _fetchCalendars(requestPermission: true);
  }

  Future<void> _fetchCalendars({bool requestPermission = true}) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final loader = widget.loadCalendars ??
        ClassroomCalendarService.instance.getReadableCalendars;
    final result = await loader(requestPermission: requestPermission);
    if (!mounted) return;

    if (result.status == CalendarFetchStatus.ok) {
      final loadedIds = result.calendars.map((c) => c.id).toSet();
      if (widget.settings.classroomCalendarIds.isEmpty &&
          _selectedIds.isEmpty) {
        _selectedIds = result.calendars
            .where((c) => c.isClassroom)
            .map((c) => c.id)
            .toSet();
      } else {
        _selectedIds = _selectedIds.intersection(loadedIds);
      }
    }

    setState(() {
      _calendars = result.calendars;
      _fetchStatus = result.status;
      _errorMessage = result.errorMessage;
      _isLoading = false;
    });
  }

  void _toggleCalendar(String id, bool selected) {
    setState(() {
      if (selected) {
        _selectedIds.add(id);
      } else {
        _selectedIds.remove(id);
      }
    });
  }

  void _toggleAllClassroom(List<DeviceCalendar> classroomCalendars) {
    final allSelected =
        classroomCalendars.every((c) => _selectedIds.contains(c.id));
    setState(() {
      if (allSelected) {
        for (final c in classroomCalendars) {
          _selectedIds.remove(c.id);
        }
      } else {
        for (final c in classroomCalendars) {
          _selectedIds.add(c.id);
        }
      }
    });
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleSync() async {
    if (_isSyncing || _selectedIds.isEmpty) return;

    setState(() => _isSyncing = true);

    final selectedList = _calendars
        .where((c) => _selectedIds.contains(c.id))
        .map((c) => c.id)
        .toList();

    final updatedSettings = widget.settings.copyWith(
      classroomCalendarIds: selectedList,
      classroomSyncPastDays: _pastDays,
      classroomLastSyncMillis: _lastSyncMillis,
    );
    widget.onSettingsChanged(updatedSettings);

    final eventsLoader = widget.loadEvents ??
        ({
          required List<String> calendarIds,
          int pastDays = 7,
          bool requestPermission = true,
        }) =>
            ClassroomCalendarService.instance.getEventsForCalendars(
              calendarIds: calendarIds,
              pastDays: pastDays,
              requestPermission: requestPermission,
            );

    final eventsResult = await eventsLoader(
      calendarIds: selectedList,
      pastDays: _pastDays,
      requestPermission: true,
    );
    if (!mounted) return;

    if (eventsResult.status != CalendarFetchStatus.ok) {
      setState(() {
        _isSyncing = false;
        if (eventsResult.status == CalendarFetchStatus.permissionDenied) {
          _fetchStatus = CalendarFetchStatus.permissionDenied;
        }
      });
      _showSnack(eventsResult.errorMessage ?? 'Could not read calendar events.');
      return;
    }

    final summary = await widget.onImportEvents(eventsResult.events);
    if (!mounted) return;

    final syncMillis = DateTime.now().millisecondsSinceEpoch;
    setState(() {
      _lastSyncMillis = syncMillis;
      _isSyncing = false;
    });

    widget.onSettingsChanged(
      updatedSettings.copyWith(classroomLastSyncMillis: syncMillis),
    );

    if (summary.importedCount == 0 && summary.skippedCount == 0) {
      _showSnack('No assignments found in the selected date range.');
    } else if (summary.importedCount == 0) {
      _showSnack(
        'All caught up — no new assignments found (${summary.skippedCount} already synced).',
      );
    } else {
      final parts = <String>[
        'Imported ${summary.importedCount} assignment${summary.importedCount == 1 ? '' : 's'}',
      ];
      if (summary.tagsAdded > 0) {
        parts.add(
          '${summary.tagsAdded} subject${summary.tagsAdded == 1 ? '' : 's'} added',
        );
      }
      final skippedNote = summary.skippedCount > 0
          ? ' (${summary.skippedCount} duplicate${summary.skippedCount == 1 ? '' : 's'} skipped)'
          : '';
      _showSnack('${parts.join(', ')}$skippedNote');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final classroomCalendars = _calendars.where((c) => c.isClassroom).toList();
    final otherCalendars = _calendars.where((c) => !c.isClassroom).toList();
    final allClassroomSelected = classroomCalendars.isNotEmpty &&
        classroomCalendars.every((c) => _selectedIds.contains(c.id));

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Classroom Calendar Sync',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Calendars',
            onPressed: _isLoading || _isSyncing
                ? null
                : () => _fetchCalendars(requestPermission: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          // ---- Info Header Card ----
          Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(
                      Icons.school_outlined,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '100% Offline Classroom Sync',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Reads Google Classroom due dates already synced to your phone\'s Android Calendar. Each class automatically becomes a color-coded Subject tag.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                        if (_lastSyncMillis != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Last synced: ${DateFormat('MMM d, y • h:mm a').format(DateTime.fromMillisecondsSinceEpoch(_lastSyncMillis!))}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 16),

          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_fetchStatus == CalendarFetchStatus.permissionDenied)
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 40,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Calendar Permission Needed',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Allow Assignment Tracker to read your Android Calendar so it can find your synced Google Classroom classes.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _fetchCalendars(requestPermission: true),
                      icon: const Icon(Icons.lock_open_outlined),
                      label: const Text('Grant Calendar Permission'),
                    ),
                  ],
                ),
              ),
            )
          else if (_fetchStatus != CalendarFetchStatus.ok)
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 36,
                      color: colorScheme.error,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _errorMessage ?? 'Could not read device calendars.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: () => _fetchCalendars(requestPermission: true),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            // ---- Google Classroom Calendars ----
            if (classroomCalendars.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Google Classroom Calendars',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                    ),
                  ),
                  TextButton(
                    onPressed: () => _toggleAllClassroom(classroomCalendars),
                    child: Text(allClassroomSelected ? 'Clear' : 'Select All'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < classroomCalendars.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _CalendarSelectTile(
                        calendar: classroomCalendars[i],
                        selected:
                            _selectedIds.contains(classroomCalendars[i].id),
                        onChanged: (v) => _toggleCalendar(
                          classroomCalendars[i].id,
                          v ?? false,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else ...[
              Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                color: colorScheme.surfaceContainerLow,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'No Google Classroom calendars found yet',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '1. Open the Google Calendar app on your phone.\n'
                        '2. Sign in with the Google account you use for Classroom.\n'
                        '3. Open Google Calendar\'s menu and ensure your Classroom calendars are checked and synced.\n'
                        '4. Tap Refresh above to detect them.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            if (otherCalendars.isNotEmpty) ...[
              const SizedBox(height: 14),
              Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                child: ExpansionTile(
                  initiallyExpanded: classroomCalendars.isEmpty,
                  shape: const Border(),
                  collapsedShape: const Border(),
                  title: Text(
                    'Other Device Calendars (${otherCalendars.length})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Optional — import deadlines from any calendar',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  children: [
                    for (var i = 0; i < otherCalendars.length; i++) ...[
                      const Divider(height: 1),
                      _CalendarSelectTile(
                        calendar: otherCalendars[i],
                        selected: _selectedIds.contains(otherCalendars[i].id),
                        onChanged: (v) => _toggleCalendar(
                          otherCalendars[i].id,
                          v ?? false,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // ---- Date Range ----
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Date Range to Import',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Includes upcoming deadlines up to 180 days ahead.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<int>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment<int>(
                            value: 0,
                            label: Text('Upcoming'),
                          ),
                          ButtonSegment<int>(
                            value: 7,
                            label: Text('Past 7d'),
                          ),
                          ButtonSegment<int>(
                            value: 30,
                            label: Text('Past 30d'),
                          ),
                        ],
                        selected: {_pastDays},
                        onSelectionChanged: (sel) {
                          if (sel.isNotEmpty) {
                            setState(() => _pastDays = sel.first);
                            widget.onSettingsChanged(
                              widget.settings.copyWith(
                                classroomSyncPastDays: sel.first,
                                classroomLastSyncMillis: _lastSyncMillis,
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed:
                    _isSyncing || _selectedIds.isEmpty ? null : _handleSync,
                icon: _isSyncing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.sync_rounded),
                label: Text(
                  _isSyncing
                      ? 'Syncing...'
                      : 'Sync Selected Calendars (${_selectedIds.length})',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _CalendarSelectTile extends StatelessWidget {
  final DeviceCalendar calendar;
  final bool selected;
  final ValueChanged<bool?> onChanged;

  const _CalendarSelectTile({
    required this.calendar,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final subtitleText = calendar.accountName.isNotEmpty
        ? calendar.accountName
        : calendar.ownerAccount;

    return CheckboxListTile(
      value: selected,
      onChanged: onChanged,
      secondary: Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          color: Color(calendar.colorValue),
          shape: BoxShape.circle,
        ),
      ),
      title: Text(
        calendar.displayName,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: subtitleText.isNotEmpty
          ? Text(
              subtitleText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            )
          : null,
    );
  }
}
