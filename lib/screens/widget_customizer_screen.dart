import 'package:flutter/material.dart';

import '../models/app_settings.dart';
import '../models/assignment.dart';
import '../models/subject_tag.dart';
import '../models/widget_config.dart';
import '../services/home_widget_service.dart';

class WidgetCustomizerScreen extends StatefulWidget {
  final AppSettings settings;
  final List<Assignment> assignments;
  final List<SubjectTag> tags;
  final ValueChanged<AppSettings> onSettingsChanged;
  final Future<bool> Function()? onPinWidget;

  const WidgetCustomizerScreen({
    super.key,
    required this.settings,
    required this.assignments,
    required this.tags,
    required this.onSettingsChanged,
    this.onPinWidget,
  });

  @override
  State<WidgetCustomizerScreen> createState() => _WidgetCustomizerScreenState();
}

class _WidgetCustomizerScreenState extends State<WidgetCustomizerScreen> {
  late WidgetConfig _config;
  late TextEditingController _titleController;

  @override
  void initState() {
    super.initState();
    _config = widget.settings.widgetConfig;
    _titleController = TextEditingController(text: _config.title);
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _updateConfig(WidgetConfig next) {
    setState(() => _config = next);
    widget.onSettingsChanged(widget.settings.copyWith(widgetConfig: next));
  }

  Future<void> _handlePinWidget() async {
    final pinFn =
        widget.onPinWidget ?? HomeWidgetService.instance.requestPinWidget;
    final pinned = await pinFn();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            pinned
                ? 'Follow your phone\'s prompt to place the widget on your Home Screen.'
                : 'Long-press your Home Screen → Widgets → Assignment Tracker to add it.',
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final brightness = MediaQuery.platformBrightnessOf(context);
    final previewSettings = widget.settings.copyWith(widgetConfig: _config);
    final payload = HomeWidgetService.instance.buildPayload(
      assignments: widget.assignments,
      tags: widget.tags,
      settings: previewSettings,
      platformBrightness: brightness,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Home Screen Widget',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          // ---- Live Preview ----
          Text(
            'LIVE PREVIEW',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          _WidgetPreviewCard(payload: payload),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _handlePinWidget,
              icon: const Icon(Icons.widgets_outlined),
              label: const Text('Add Widget to Home Screen'),
            ),
          ),

          const SizedBox(height: 24),

          // ---- Widget Title ----
          Text(
            'Widget Title',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _titleController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(
              hintText: 'e.g., Upcoming Tasks, Homework, Study Plan',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.title),
            ),
            onChanged: (value) {
              _updateConfig(
                _config.copyWith(
                  title: value.trim().isEmpty ? 'Upcoming Tasks' : value,
                ),
              );
            },
          ),

          const SizedBox(height: 24),

          // ---- What to Show ----
          Text(
            'What to Show',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: WidgetFilterMode.values.map((mode) {
              final selected = _config.filterMode == mode;
              return ChoiceChip(
                label: Text(mode.label),
                selected: selected,
                onSelected: (_) {
                  if (mode == WidgetFilterMode.bySubject &&
                      _config.subjectId == null &&
                      widget.tags.isNotEmpty) {
                    _updateConfig(
                      _config.copyWith(
                        filterMode: mode,
                        subjectId: widget.tags.first.id,
                      ),
                    );
                  } else {
                    _updateConfig(_config.copyWith(filterMode: mode));
                  }
                },
              );
            }).toList(),
          ),

          // Subject selector when By Subject is chosen
          if (_config.filterMode == WidgetFilterMode.bySubject) ...[
            const SizedBox(height: 12),
            if (widget.tags.isEmpty)
              Text(
                'No subject tags yet. Add subjects in the Subjects tab first.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: widget.tags.map((tag) {
                  final selected = _config.subjectId == tag.id;
                  return FilterChip(
                    avatar: CircleAvatar(
                      backgroundColor: tag.color,
                      radius: 6,
                    ),
                    label: Text(tag.name),
                    selected: selected,
                    selectedColor: tag.color.withValues(alpha: 0.2),
                    onSelected: (_) {
                      _updateConfig(_config.copyWith(subjectId: tag.id));
                    },
                  );
                }).toList(),
              ),
          ],

          // Custom assignment checklist when Custom Pick is chosen
          if (_config.filterMode == WidgetFilterMode.customPick) ...[
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              child: widget.assignments.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'No assignments yet. Add assignments first to pin them to your widget.',
                      ),
                    )
                  : Column(
                      children: widget.assignments.map((a) {
                        final id = a.id;
                        final checked =
                            id != null && _config.pinnedAssignmentIds.contains(id);
                        return CheckboxListTile(
                          value: checked,
                          title: Text(
                            a.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            a.isCompleted ? 'Completed' : 'Pending',
                            style: theme.textTheme.bodySmall,
                          ),
                          onChanged: id == null
                              ? null
                              : (v) {
                                  final nextIds =
                                      List<int>.from(_config.pinnedAssignmentIds);
                                  if (v == true) {
                                    if (!nextIds.contains(id)) nextIds.add(id);
                                  } else {
                                    nextIds.remove(id);
                                  }
                                  _updateConfig(
                                    _config.copyWith(
                                      pinnedAssignmentIds: nextIds,
                                    ),
                                  );
                                },
                        );
                      }).toList(),
                    ),
            ),
          ],

          const SizedBox(height: 24),

          // ---- Widget Theme ----
          Text(
            'Widget Style',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: WidgetStyle.values.map((s) {
              final selected = _config.style == s;
              return ChoiceChip(
                label: Text(s.label),
                selected: selected,
                onSelected: (_) => _updateConfig(_config.copyWith(style: s)),
              );
            }).toList(),
          ),

          const SizedBox(height: 24),

          // ---- Max Tasks ----
          Text(
            'Max Tasks Displayed',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment<int>(value: 3, label: Text('3 tasks')),
                ButtonSegment<int>(value: 5, label: Text('5 tasks')),
                ButtonSegment<int>(value: 7, label: Text('7 tasks')),
              ],
              selected: {_config.maxItems},
              onSelectionChanged: (sel) {
                if (sel.isNotEmpty) {
                  _updateConfig(_config.copyWith(maxItems: sel.first));
                }
              },
            ),
          ),

          const SizedBox(height: 20),

          // ---- Display Toggles ----
          Card(
            margin: EdgeInsets.zero,
            elevation: 0,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Show Subject Name'),
                  subtitle: const Text('Display subject tag next to each task'),
                  value: _config.showSubject,
                  onChanged: (v) => _updateConfig(_config.copyWith(showSubject: v)),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Show Deadline'),
                  subtitle: const Text('Display due date and overdue alerts'),
                  value: _config.showDeadline,
                  onChanged: (v) =>
                      _updateConfig(_config.copyWith(showDeadline: v)),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Include Completed Tasks'),
                  subtitle: const Text('Show checked-off assignments in widget'),
                  value: _config.showCompleted,
                  onChanged: (v) =>
                      _updateConfig(_config.copyWith(showCompleted: v)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _WidgetPreviewCard extends StatelessWidget {
  final WidgetPayload payload;

  const _WidgetPreviewCard({required this.payload});

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color border;
    final Color headerColor;
    final Color primaryText;
    final Color secondaryText;
    final Color accent;
    final Color overdue;

    final isTransparent = payload.resolvedStyle == 'transparent';

    switch (payload.resolvedStyle) {
      case 'dark':
        bg = const Color(0xFF1C1F26);
        border = const Color(0xFF2E3340);
        headerColor = const Color(0xFFF3F4F6);
        primaryText = const Color(0xFFF9FAFB);
        secondaryText = const Color(0xFF9CA3AF);
        accent = const Color(0xFF8C9EFF);
        overdue = const Color(0xFFFF8A80);
      case 'indigo':
        bg = const Color(0xFF1E2554);
        border = const Color(0xFF39448A);
        headerColor = Colors.white;
        primaryText = const Color(0xFFF8FAFC);
        secondaryText = const Color(0xFFC7D2FE);
        accent = const Color(0xFFA5B4FC);
        overdue = const Color(0xFFFCA5A5);
      case 'transparent':
        bg = const Color(0x4D0F172A);
        border = const Color(0x4DFFFFFF);
        headerColor = Colors.white;
        primaryText = Colors.white;
        secondaryText = const Color(0xFFE2E8F0);
        accent = const Color(0xFFC7D2FE);
        overdue = const Color(0xFFFCA5A5);
      default:
        bg = Colors.white;
        border = const Color(0xFFE2E6F0);
        headerColor = const Color(0xFF111827);
        primaryText = const Color(0xFF1F2937);
        secondaryText = const Color(0xFF6B7280);
        accent = const Color(0xFF3F51B5);
        overdue = const Color(0xFFDC2626);
    }

    final card = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.asset(
                  'assets/images/app_logo.png',
                  width: 22,
                  height: 22,
                  errorBuilder: (_, _, _) =>
                      Icon(Icons.assignment_turned_in, size: 20, color: accent),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  payload.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: headerColor,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                payload.countLabel,
                style: TextStyle(
                  color: accent,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (payload.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  payload.emptyText,
                  style: TextStyle(color: secondaryText, fontSize: 13),
                ),
              ),
            )
          else
            ...payload.items.map(
              (item) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.isCompleted ? '✓ ' : '• '}${item.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: item.isCompleted ? secondaryText : primaryText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (item.meta.isNotEmpty)
                      Text(
                        item.meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: (item.isOverdue && !item.isCompleted)
                              ? overdue
                              : secondaryText,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (payload.moreText.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              payload.moreText,
              style: TextStyle(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );

    if (!isTransparent) return card;

    // Show a subtle modern wallpaper backdrop so the transparent glass look is visible in preview
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF312E81),
            Color(0xFF1D4ED8),
            Color(0xFF0F766E),
          ],
        ),
      ),
      child: card,
    );
  }
}
