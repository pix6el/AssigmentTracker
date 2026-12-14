import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/assignment.dart';
import '../models/subject_tag.dart';
import 'tag_editor_dialog.dart';

class AssignmentFormResult {
  final Assignment assignment;
  final bool syncToCalendar;

  const AssignmentFormResult({
    required this.assignment,
    required this.syncToCalendar,
  });
}

Future<AssignmentFormResult?> showAssignmentFormSheet(
  BuildContext context, {
  Assignment? existing,
  DateTime? initialDate,
  required List<SubjectTag> tags,
  required Future<SubjectTag?> Function(SubjectTag tag) onCreateTag,
  String calendarAppLabel = 'Default Android Calendar',
  bool isInAppCalendarOnly = false,
}) {
  return showModalBottomSheet<AssignmentFormResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _AssignmentFormSheet(
      existing: existing,
      initialDate: initialDate,
      tags: tags,
      onCreateTag: onCreateTag,
      calendarAppLabel: calendarAppLabel,
      isInAppCalendarOnly: isInAppCalendarOnly,
    ),
  );
}

class _AssignmentFormSheet extends StatefulWidget {
  final Assignment? existing;
  final DateTime? initialDate;
  final List<SubjectTag> tags;
  final Future<SubjectTag?> Function(SubjectTag tag) onCreateTag;
  final String calendarAppLabel;
  final bool isInAppCalendarOnly;

  const _AssignmentFormSheet({
    this.existing,
    this.initialDate,
    required this.tags,
    required this.onCreateTag,
    required this.calendarAppLabel,
    required this.isInAppCalendarOnly,
  });

  @override
  State<_AssignmentFormSheet> createState() => _AssignmentFormSheetState();
}

class _AssignmentFormSheetState extends State<_AssignmentFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  final _subtaskController = TextEditingController();
  late List<SubjectTag> _tags;
  int? _selectedTagId;
  late DateTime _deadline;
  late bool _syncToCalendar;
  late AssignmentPriority _priority;
  late List<SubtaskItem> _subtasks;

  @override
  void initState() {
    super.initState();
    _tags = List<SubjectTag>.from(widget.tags);
    _titleController = TextEditingController(
      text: widget.existing?.title ?? '',
    );
    _descriptionController = TextEditingController(
      text: widget.existing?.description ?? '',
    );
    _selectedTagId = widget.existing?.subjectId ??
        (_tags.isNotEmpty ? _tags.first.id : null);
    _priority = widget.existing?.priority ?? AssignmentPriority.medium;
    _subtasks = List<SubtaskItem>.from(widget.existing?.subtasks ?? const []);

    if (widget.existing != null) {
      _deadline = widget.existing!.deadline;
      _syncToCalendar =
          !widget.isInAppCalendarOnly && widget.existing!.hasAppSyncedCalendarEvent;
    } else {
      final base = widget.initialDate ?? DateTime.now().add(const Duration(days: 1));
      _deadline = DateTime(base.year, base.month, base.day, 23, 59);
      _syncToCalendar = !widget.isInAppCalendarOnly;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _subtaskController.dispose();
    super.dispose();
  }

  void _addSubtask() {
    final text = _subtaskController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _subtasks.add(SubtaskItem(title: text));
      _subtaskController.clear();
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        _deadline = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _deadline.hour,
          _deadline.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_deadline),
    );
    if (picked != null) {
      setState(() {
        _deadline = DateTime(
          _deadline.year,
          _deadline.month,
          _deadline.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  void _setQuickDeadline(int daysFromNow) {
    final target = DateTime.now().add(Duration(days: daysFromNow));
    setState(() {
      _deadline = DateTime(target.year, target.month, target.day, 23, 59);
    });
  }

  Future<void> _createNewTagInline() async {
    final created = await showTagEditorDialog(context, allTags: _tags);
    if (created == null) return;
    final saved = await widget.onCreateTag(created);
    if (saved != null && mounted) {
      setState(() {
        _tags.add(saved);
        _tags.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
        _selectedTagId = saved.id;
      });
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    // Also capture any subtask text the user typed without pressing '+'
    final pendingSubtask = _subtaskController.text.trim();
    final finalSubtasks = List<SubtaskItem>.from(_subtasks);
    if (pendingSubtask.isNotEmpty) {
      finalSubtasks.add(SubtaskItem(title: pendingSubtask));
    }
    final assignment = Assignment(
      id: widget.existing?.id,
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      deadline: _deadline,
      subjectId: _selectedTagId,
      isCompleted: widget.existing?.isCompleted ?? false,
      calendarEventId: widget.existing?.calendarEventId,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
      priority: _priority,
      subtasks: finalSubtasks,
    );
    Navigator.of(context).pop(
      AssignmentFormResult(
        assignment: assignment,
        syncToCalendar: _syncToCalendar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.existing != null;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isEditing ? 'Edit Assignment' : 'New Assignment',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _titleController,
                autofocus: !isEditing,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Assignment Title',
                  hintText: 'e.g., Chapter 5 Lab Report',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter an assignment title';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descriptionController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  hintText: 'Submission link, page numbers, requirements...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Subject Tag',
                    style: theme.textTheme.labelLarge,
                  ),
                  TextButton.icon(
                    onPressed: _createNewTagInline,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('New Tag'),
                  ),
                ],
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('None'),
                    selected: _selectedTagId == null,
                    onSelected: (_) => setState(() => _selectedTagId = null),
                  ),
                  ..._tags.map((tag) {
                    final selected = _selectedTagId == tag.id;
                    return ChoiceChip(
                      avatar: CircleAvatar(
                        backgroundColor: tag.color,
                        radius: 6,
                      ),
                      label: Text(tag.name),
                      selected: selected,
                      selectedColor: tag.color.withValues(alpha: 0.2),
                      onSelected: (_) =>
                          setState(() => _selectedTagId = tag.id),
                    );
                  }),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'Priority',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<AssignmentPriority>(
                  showSelectedIcon: false,
                  segments: AssignmentPriority.values
                      .map(
                        (p) => ButtonSegment<AssignmentPriority>(
                          value: p,
                          icon: Icon(Icons.flag_outlined, size: 16, color: p.color),
                          label: Text(p.label),
                        ),
                      )
                      .toList(),
                  selected: {_priority},
                  onSelectionChanged: (sel) {
                    if (sel.isNotEmpty) {
                      setState(() => _priority = sel.first);
                    }
                  },
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Subtasks / Checklist',
                    style: theme.textTheme.labelLarge,
                  ),
                  if (_subtasks.isNotEmpty)
                    Text(
                      '${_subtasks.where((s) => s.isDone).length}/${_subtasks.length} done',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _subtaskController,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addSubtask(),
                      decoration: const InputDecoration(
                        hintText: 'Add a step (e.g., Read Chapter 4)',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: _addSubtask,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add'),
                  ),
                ],
              ),
              if (_subtasks.isNotEmpty) ...[
                const SizedBox(height: 8),
                ...List.generate(_subtasks.length, (index) {
                  final item = _subtasks[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        Checkbox(
                          visualDensity: VisualDensity.compact,
                          value: item.isDone,
                          onChanged: (v) {
                            setState(() {
                              _subtasks[index] =
                                  item.copyWith(isDone: v ?? false);
                            });
                          },
                        ),
                        Expanded(
                          child: Text(
                            item.title,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              decoration: item.isDone
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: item.isDone
                                  ? theme.colorScheme.onSurfaceVariant
                                  : null,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close, size: 18),
                          tooltip: 'Remove step',
                          onPressed: () {
                            setState(() => _subtasks.removeAt(index));
                          },
                        ),
                      ],
                    ),
                  );
                }),
              ],
              const SizedBox(height: 16),
              Text(
                'Deadline',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined, size: 18),
                      label: Text(DateFormat('EEE, MMM d, y').format(_deadline)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.access_time, size: 18),
                    label: Text(DateFormat('h:mm a').format(_deadline)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    label: const Text('Today 11:59 PM'),
                    onPressed: () => _setQuickDeadline(0),
                  ),
                  ActionChip(
                    label: const Text('Tomorrow 11:59 PM'),
                    onPressed: () => _setQuickDeadline(1),
                  ),
                  ActionChip(
                    label: const Text('In 7 Days'),
                    onPressed: () => _setQuickDeadline(7),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (widget.isInAppCalendarOnly)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_view_month_outlined),
                  title: const Text('Saved to In-App Calendar'),
                  subtitle: const Text(
                    'External calendar app is off (change in Settings).',
                  ),
                )
              else
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: const Icon(Icons.event_note),
                  title: Text(
                    isEditing
                        ? 'Open in external Calendar app'
                        : 'Add deadline to Calendar app',
                  ),
                  subtitle: Text(
                    'Using: ${widget.calendarAppLabel} (change in Settings)',
                  ),
                  value: _syncToCalendar,
                  onChanged: (v) => setState(() => _syncToCalendar = v),
                ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: Icon(isEditing ? Icons.save_outlined : Icons.add_task),
                  label: Text(isEditing ? 'Save Changes' : 'Add Assignment'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
