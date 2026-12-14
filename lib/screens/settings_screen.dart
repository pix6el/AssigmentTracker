import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/app_settings.dart';
import '../models/assignment.dart';
import '../models/notification_settings.dart';
import '../models/subject_tag.dart';
import '../services/notification_service.dart';
import 'widget_customizer_screen.dart';

class SettingsScreen extends StatelessWidget {
  final AppSettings settings;
  final List<Assignment> assignments;
  final List<SubjectTag> tags;
  final ValueChanged<AppSettings> onSettingsChanged;
  final Future<void> Function()? onExportBackup;
  final Future<void> Function()? onImportBackup;
  final VoidCallback? onOpenClassroomSync;
  final VoidCallback? onOpenCloudSync;
  final String? cloudUserEmail;

  const SettingsScreen({
    super.key,
    required this.settings,
    this.assignments = const [],
    this.tags = const [],
    required this.onSettingsChanged,
    this.onExportBackup,
    this.onImportBackup,
    this.onOpenClassroomSync,
    this.onOpenCloudSync,
    this.cloudUserEmail,
  });

  String _cloudSyncSubtitle() {
    final email = cloudUserEmail;
    if (email == null || email.isEmpty) {
      return 'Sign in to sync between your phone and PC browser';
    }
    final lastSync = settings.cloudLastSyncMillis;
    if (lastSync == null) return '$email • Connected';
    final formatted = DateFormat('MMM d, h:mm a').format(
      DateTime.fromMillisecondsSinceEpoch(lastSync),
    );
    return '$email • Synced $formatted';
  }

  String _classroomSyncSubtitle() {
    final count = settings.classroomCalendarIds.length;
    if (count == 0) {
      return 'Import due dates offline from synced Classroom calendars';
    }
    final countLabel = '$count calendar${count == 1 ? '' : 's'} linked';
    final lastSync = settings.classroomLastSyncMillis;
    if (lastSync == null) return countLabel;
    final formatted = DateFormat('MMM d, h:mm a').format(
      DateTime.fromMillisecondsSinceEpoch(lastSync),
    );
    return '$countLabel • Synced $formatted';
  }

  String _themeLabel(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Light mode';
      case ThemeMode.dark:
        return 'Dark mode';
      case ThemeMode.system:
        return 'Follows your phone\'s system theme';
    }
  }

  static void showHowToUseSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;

        const steps = [
          (
            icon: Icons.add_task,
            title: '1. Add Assignments',
            description:
                'Tap "+ Add Assignment" to enter a title, optional notes, subject tag, and deadline. Use quick chips like Today, Tomorrow, or In 7 Days to set due dates faster.',
          ),
          (
            icon: Icons.label_outline,
            title: '2. Organize by Subject',
            description:
                'Open the Subjects tab to create or color-code tags for each class. Filter your Assignments list by tapping any subject chip at the top.',
          ),
          (
            icon: Icons.calendar_month_outlined,
            title: '3. View Deadlines on Calendar',
            description:
                'Switch to the Calendar tab to see colored dots on dates with deadlines. Tap any day to view its tasks or tap "+ Add for Day" to schedule one.',
          ),
          (
            icon: Icons.event_available_outlined,
            title: '4. Choose Your Calendar Mode',
            description:
                'In Settings, choose In-App Calendar to keep everything inside this app, Default Android Calendar to open your phone\'s calendar, or Ask Every Time to pick any calendar app.',
          ),
          (
            icon: Icons.check_circle_outline,
            title: '5. Complete & Stay Focused',
            description:
                'Check the box on a card when an assignment is done. Use "Hide completed" to focus only on upcoming and overdue work.',
          ),
          (
            icon: Icons.widgets_outlined,
            title: '6. Add & Customize Home Screen Widget',
            description:
                'Go to Settings → Customize Home Widget to add a live task widget to your Android home screen. Pick your own title, filter (Upcoming, Due Today, By Subject, or Custom Pick), and style including Light, Dark, Indigo, or Transparent.',
          ),
          (
            icon: Icons.notifications_active_outlined,
            title: '7. Customize Deadline Notifications',
            description:
                'By default, Assignment Tracker notifies you 1 day before each deadline at 9:00 AM. In Settings → Notifications, you can change how many days before (e.g., 2 days before, each day until due), how many times per day, and your preferred reminder time.',
          ),
          (
            icon: Icons.backup_outlined,
            title: '8. Backup & Restore Your Data',
            description:
                'Go to Settings → Backup & Restore to export all assignments, subtasks, subject tags, and settings to a JSON file. Use Restore from Backup when switching phones to merge or replace your data.',
          ),
          (
            icon: Icons.school_outlined,
            title: '9. Sync Google Classroom (Offline)',
            description:
                'Go to Settings → Google Classroom Calendar Sync to import assignment due dates directly from your phone\'s synced Classroom calendars — 100% offline with automatic subject tags and duplicate protection.',
          ),
          (
            icon: Icons.cloud_sync_outlined,
            title: '10. Cloud Sync (Phone & PC)',
            description:
                'Optionally sign in under Settings → Cloud Sync (Phone & PC) to keep your assignments, subtasks, subjects, and theme synced in real time with your PC browser.',
          ),
        ];

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          builder: (context, scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              children: [
                Text(
                  'How to Use',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Quick guide to tracking your assignments and deadlines.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                ...steps.map(
                  (step) => Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(color: colorScheme.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: colorScheme.primaryContainer,
                            child: Icon(
                              step.icon,
                              size: 20,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  step.title,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  step.description,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Got It'),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAboutAppDialog(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/images/app_logo.png',
                width: 44,
                height: 44,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => CircleAvatar(
                  backgroundColor: colorScheme.primaryContainer,
                  child: Icon(
                    Icons.assignment_turned_in_outlined,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Assignment Tracker'),
                  Text(
                    'Version 1.0.0',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'A simple, distraction-free student planner for tracking homework, projects, and deadlines.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            const _AboutFeatureRow(
              icon: Icons.offline_pin_outlined,
              text: '100% Offline — all data stays privately on your device',
            ),
            const SizedBox(height: 8),
            const _AboutFeatureRow(
              icon: Icons.palette_outlined,
              text: 'Light, Dark, and System theme modes',
            ),
            const SizedBox(height: 8),
            const _AboutFeatureRow(
              icon: Icons.calendar_month_outlined,
              text:
                  'Choose between In-App Calendar, Default Android Calendar, or Ask Every Time',
            ),
            const SizedBox(height: 8),
            const _AboutFeatureRow(
              icon: Icons.widgets_outlined,
              text:
                  'Customizable Android Home Screen Widget with Transparent, Light, Dark, and Indigo styles',
            ),
            const SizedBox(height: 8),
            const _AboutFeatureRow(
              icon: Icons.notifications_active_outlined,
              text:
                  'Offline deadline notifications (default 1 day before, customizable days & daily frequency)',
            ),
            const SizedBox(height: 8),
            const _AboutFeatureRow(
              icon: Icons.backup_outlined,
              text:
                  'JSON Backup & Restore for assignments, subtasks, and subject tags',
            ),
            const SizedBox(height: 8),
            const _AboutFeatureRow(
              icon: Icons.school_outlined,
              text:
                  'Offline Google Classroom Calendar sync via your phone\'s synced calendars',
            ),
            const SizedBox(height: 8),
            const _AboutFeatureRow(
              icon: Icons.cloud_sync_outlined,
              text:
                  'Optional Cloud Sync to view and manage tasks on your PC browser',
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 112),
      children: [
        // ---- Quick Status Overview ----
        _SettingsOverviewCard(settings: settings),
        const SizedBox(height: 20),

        // ---- 0. Cloud Sync (Phone & PC) ----
        const _SectionHeader(
          icon: Icons.cloud_sync_outlined,
          title: 'Cloud Sync',
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: colorScheme.primaryContainer,
              child: Icon(
                cloudUserEmail != null && cloudUserEmail!.isNotEmpty
                    ? Icons.cloud_done_outlined
                    : Icons.cloud_sync_outlined,
                size: 20,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            title: const Text(
              'Cloud Sync (Phone & PC)',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(_cloudSyncSubtitle()),
            trailing: const Icon(Icons.chevron_right),
            onTap: onOpenCloudSync,
          ),
        ),
        const SizedBox(height: 22),

        // ---- 1. Appearance ----
        const _SectionHeader(
          icon: Icons.palette_outlined,
          title: 'Appearance',
        ),
        const SizedBox(height: 8),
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'App Theme',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _themeLabel(settings.themeMode),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.system,
                        icon: Icon(Icons.brightness_auto_outlined, size: 17),
                        label: Text('System'),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined, size: 17),
                        label: Text('Light'),
                      ),
                      ButtonSegment<ThemeMode>(
                        value: ThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined, size: 17),
                        label: Text('Dark'),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (selection) {
                      if (selection.isNotEmpty) {
                        onSettingsChanged(
                          settings.copyWith(themeMode: selection.first),
                        );
                      }
                    },
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(height: 1),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Color Theme',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      settings.colorTheme.label,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AppColorTheme.values.map((palette) {
                    final selected = settings.colorTheme == palette;
                    final swatchColor = theme.brightness == Brightness.dark
                        ? palette.darkPrimary
                        : palette.lightPrimary;
                    return InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () {
                        onSettingsChanged(
                          settings.copyWith(colorTheme: palette),
                        );
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? swatchColor.withValues(alpha: 0.14)
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: selected
                                ? swatchColor
                                : colorScheme.outlineVariant,
                            width: selected ? 1.6 : 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 16,
                              height: 16,
                              decoration: BoxDecoration(
                                color: swatchColor,
                                shape: BoxShape.circle,
                              ),
                              child: selected
                                  ? const Icon(
                                      Icons.check,
                                      size: 11,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              palette.label,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected
                                    ? swatchColor
                                    : colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 22),

        if (!kIsWeb) ...[
          // ---- 2. Calendar ----
          const _SectionHeader(
            icon: Icons.calendar_month_outlined,
            title: 'Calendar',
          ),
          const SizedBox(height: 8),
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
                _CalendarOptionTile(
                  icon: Icons.calendar_view_month_outlined,
                  title: 'In-App Calendar',
                  subtitle: 'Keep deadlines inside this app\'s Calendar tab.',
                  selected: settings.calendarMode == CalendarAppMode.inAppOnly,
                  onTap: () {
                    onSettingsChanged(
                      settings.copyWith(calendarMode: CalendarAppMode.inAppOnly),
                    );
                  },
                ),
                const Divider(height: 1),
                _CalendarOptionTile(
                  icon: Icons.phone_android_outlined,
                  title: 'Default Android Calendar',
                  subtitle: 'Open your phone\'s default Calendar app.',
                  selected:
                      settings.calendarMode == CalendarAppMode.defaultAndroid,
                  onTap: () {
                    onSettingsChanged(
                      settings.copyWith(
                        calendarMode: CalendarAppMode.defaultAndroid,
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
                _CalendarOptionTile(
                  icon: Icons.open_in_new_outlined,
                  title: 'Ask Every Time',
                  subtitle: 'Choose Google Calendar or any app each time.',
                  selected: settings.calendarMode == CalendarAppMode.askEveryTime,
                  onTap: () {
                    onSettingsChanged(
                      settings.copyWith(
                        calendarMode: CalendarAppMode.askEveryTime,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: colorScheme.primaryContainer,
                child: Icon(
                  Icons.school_outlined,
                  size: 20,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
              title: const Text(
                'Google Classroom Calendar Sync',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(_classroomSyncSubtitle()),
              trailing: const Icon(Icons.chevron_right),
              onTap: onOpenClassroomSync,
            ),
          ),

          const SizedBox(height: 22),

          // ---- 3. Notifications ----
          const _SectionHeader(
            icon: Icons.notifications_active_outlined,
            title: 'Notifications',
          ),
          const SizedBox(height: 8),
          _NotificationsCard(
            notif: settings.notificationSettings,
            onChanged: (nextNotif) {
              onSettingsChanged(
                settings.copyWith(notificationSettings: nextNotif),
              );
            },
          ),

          const SizedBox(height: 22),
        ],

        // ---- 4. Home Widget & Data ----
        const _SectionHeader(
          icon: Icons.folder_copy_outlined,
          title: kIsWeb ? 'Backup & Restore' : 'Widget & Data',
        ),
        const SizedBox(height: 8),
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
              if (!kIsWeb) ...[
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: colorScheme.primaryContainer,
                    child: Icon(
                      Icons.dashboard_customize_outlined,
                      size: 20,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                  title: const Text(
                    'Customize Home Widget',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${settings.widgetConfig.title} • ${settings.widgetConfig.summary}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => WidgetCustomizerScreen(
                          settings: settings,
                          assignments: assignments,
                          tags: tags,
                          onSettingsChanged: onSettingsChanged,
                        ),
                      ),
                    );
                  },
                ),
                const Divider(height: 1),
              ],
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: colorScheme.primaryContainer,
                  child: Icon(
                    Icons.file_upload_outlined,
                    size: 20,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                title: const Text(
                  'Export Backup (JSON)',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${assignments.length} assignment${assignments.length == 1 ? '' : 's'} • ${tags.length} subject${tags.length == 1 ? '' : 's'}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: onExportBackup,
              ),
              const Divider(height: 1),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: colorScheme.secondaryContainer,
                  child: Icon(
                    Icons.file_download_outlined,
                    size: 20,
                    color: colorScheme.onSecondaryContainer,
                  ),
                ),
                title: const Text(
                  'Restore from Backup',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'Import assignments, subtasks & subjects',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: onImportBackup,
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        // ---- 5. Help & About ----
        const _SectionHeader(
          icon: Icons.help_outline,
          title: 'Help & About',
        ),
        const SizedBox(height: 8),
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
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: colorScheme.primaryContainer,
                  child: Icon(
                    Icons.menu_book_outlined,
                    size: 20,
                    color: colorScheme.onPrimaryContainer,
                  ),
                ),
                title: const Text(
                  'How to Use',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Quick guide to all features'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => SettingsScreen.showHowToUseSheet(context),
              ),
              const Divider(height: 1),
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: colorScheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.info_outline,
                    size: 20,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                title: const Text(
                  'About App',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Assignment Tracker v1.0.0 • 100% Offline'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showAboutAppDialog(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SettingsOverviewCard extends StatelessWidget {
  final AppSettings settings;

  const _SettingsOverviewCard({required this.settings});

  String _shortTheme() {
    final mode = switch (settings.themeMode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'Auto',
    };
    return '$mode • ${settings.colorTheme.label}';
  }

  String _shortCalendar() {
    switch (settings.calendarMode) {
      case CalendarAppMode.inAppOnly:
        return 'In-App';
      case CalendarAppMode.defaultAndroid:
        return 'Android';
      case CalendarAppMode.askEveryTime:
        return 'Ask';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final notif = settings.notificationSettings;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            _OverviewItem(
              icon: Icons.palette_outlined,
              label: 'Theme',
              value: _shortTheme(),
            ),
            Container(
              width: 1,
              height: 30,
              color: colorScheme.outlineVariant,
            ),
            _OverviewItem(
              icon: Icons.calendar_today_outlined,
              label: 'Calendar',
              value: _shortCalendar(),
            ),
            Container(
              width: 1,
              height: 30,
              color: colorScheme.outlineVariant,
            ),
            _OverviewItem(
              icon: notif.enabled
                  ? Icons.notifications_active_outlined
                  : Icons.notifications_off_outlined,
              label: 'Reminders',
              value: notif.enabled ? notif.formattedTime : 'Off',
            ),
          ],
        ),
      ),
    );
  }
}

class _OverviewItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _OverviewItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 18, color: colorScheme.primary),
          const SizedBox(height: 4),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationsCard extends StatelessWidget {
  final NotificationSettings notif;
  final ValueChanged<NotificationSettings> onChanged;

  const _NotificationsCard({
    required this.notif,
    required this.onChanged,
  });

  static const _dayOptions = [
    (days: 0, label: 'Same Day'),
    (days: 1, label: '1 Day Before'),
    (days: 2, label: '2 Days Before'),
    (days: 3, label: '3 Days Before'),
    (days: 5, label: '5 Days Before'),
    (days: 7, label: '7 Days Before'),
  ];

  Future<void> _pickTime(BuildContext context) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: notif.notifyTime,
    );
    if (picked != null) {
      onChanged(
        notif.copyWith(notifyHour: picked.hour, notifyMinute: picked.minute),
      );
    }
  }

  Future<void> _sendTest(BuildContext context) async {
    final sent = await NotificationService.instance.sendTestNotification();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            sent
                ? 'Test notification sent!'
                : 'Enable notification permission in Android Settings to receive reminders.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile(
            secondary: CircleAvatar(
              backgroundColor: notif.enabled
                  ? colorScheme.primaryContainer
                  : colorScheme.surfaceContainerHighest,
              child: Icon(
                notif.enabled
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
                size: 20,
                color: notif.enabled
                    ? colorScheme.onPrimaryContainer
                    : colorScheme.onSurfaceVariant,
              ),
            ),
            title: const Text(
              'Deadline Reminders',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(notif.scheduleDescription),
            value: notif.enabled,
            onChanged: (value) async {
              if (value) {
                await NotificationService.instance.requestPermission();
              }
              onChanged(notif.copyWith(enabled: value));
            },
          ),
          if (notif.enabled) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'When to Start Notifying',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _dayOptions.map((opt) {
                      final selected = notif.daysBefore == opt.days;
                      return ChoiceChip(
                        label: Text(opt.label),
                        selected: selected,
                        onSelected: (_) =>
                            onChanged(notif.copyWith(daysBefore: opt.days)),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'How Many Times Each Day',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<int>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment<int>(value: 1, label: Text('1× / day')),
                        ButtonSegment<int>(value: 2, label: Text('2× / day')),
                        ButtonSegment<int>(value: 3, label: Text('3× / day')),
                      ],
                      selected: {notif.timesPerDay},
                      onSelectionChanged: (sel) {
                        if (sel.isNotEmpty) {
                          onChanged(notif.copyWith(timesPerDay: sel.first));
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _pickTime(context),
                          icon: const Icon(Icons.access_time, size: 18),
                          label: Text('Time: ${notif.formattedTime}'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      TextButton.icon(
                        onPressed: () => _sendTest(context),
                        icon: const Icon(Icons.send_outlined, size: 16),
                        label: const Text('Test'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionHeader({
    required this.icon,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.bold,
            color: theme.colorScheme.primary,
          ),
        ),
      ],
    );
  }
}

class _CalendarOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _CalendarOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: selected
            ? colorScheme.primaryContainer
            : colorScheme.surfaceContainerHighest,
        child: Icon(
          icon,
          size: 20,
          color: selected
              ? colorScheme.onPrimaryContainer
              : colorScheme.onSurfaceVariant,
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        ),
      ),
      subtitle: Text(subtitle),
      trailing: Icon(
        selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: selected ? colorScheme.primary : colorScheme.outline,
      ),
      onTap: onTap,
    );
  }
}

class _AboutFeatureRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _AboutFeatureRow({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
