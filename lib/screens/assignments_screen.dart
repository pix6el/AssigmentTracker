import 'package:flutter/material.dart';

import '../models/assignment.dart';
import '../models/subject_tag.dart';
import '../widgets/assignment_card.dart';

class AssignmentsScreen extends StatefulWidget {
  final List<Assignment> assignments;
  final List<SubjectTag> tags;
  final ValueChanged<Assignment> onToggleComplete;
  final ValueChanged<Assignment> onEdit;
  final ValueChanged<Assignment> onDelete;
  final ValueChanged<Assignment> onSyncToCalendar;
  final bool isInAppCalendarOnly;

  const AssignmentsScreen({
    super.key,
    required this.assignments,
    required this.tags,
    required this.onToggleComplete,
    required this.onEdit,
    required this.onDelete,
    required this.onSyncToCalendar,
    this.isInAppCalendarOnly = false,
  });

  @override
  State<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends State<AssignmentsScreen> {
  int? _selectedTagId;
  bool _showCompleted = true;

  SubjectTag? _findTag(int? tagId) {
    if (tagId == null) return null;
    for (final tag in widget.tags) {
      if (tag.id == tagId) return tag;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // Reset tag filter if the selected tag was deleted
    if (_selectedTagId != null && _findTag(_selectedTagId) == null) {
      _selectedTagId = null;
    }

    final pendingCount =
        widget.assignments.where((a) => !a.isCompleted).length;
    final overdueCount =
        widget.assignments.where((a) => a.isOverdue).length;
    final dueSoonCount =
        widget.assignments.where((a) => a.isDueSoon).length;
    final completedCount =
        widget.assignments.where((a) => a.isCompleted).length;

    final filtered = widget.assignments.where((a) {
      if (_selectedTagId != null && a.subjectId != _selectedTagId) {
        return false;
      }
      if (!_showCompleted && a.isCompleted) {
        return false;
      }
      return true;
    }).toList();

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                _SummaryTile(
                  label: 'Pending',
                  count: pendingCount,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Due Soon',
                  count: dueSoonCount,
                  color: Colors.orange.shade700,
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Overdue',
                  count: overdueCount,
                  color: colorScheme.error,
                ),
                const SizedBox(width: 8),
                _SummaryTile(
                  label: 'Done',
                  count: completedCount,
                  color: Colors.green.shade700,
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: const Text('All Subjects'),
                    selected: _selectedTagId == null,
                    onSelected: (_) => setState(() => _selectedTagId = null),
                  ),
                ),
                ...widget.tags.map((tag) {
                  final selected = _selectedTagId == tag.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      avatar: CircleAvatar(
                        backgroundColor: tag.color,
                        radius: 6,
                      ),
                      label: Text(tag.name),
                      selected: selected,
                      selectedColor: tag.color.withValues(alpha: 0.2),
                      onSelected: (_) {
                        setState(() {
                          _selectedTagId = selected ? null : tag.id;
                        });
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${filtered.length} assignment${filtered.length == 1 ? '' : 's'}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                TextButton.icon(
                  onPressed: () =>
                      setState(() => _showCompleted = !_showCompleted),
                  icon: Icon(
                    _showCompleted
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 16,
                  ),
                  label: Text(
                    _showCompleted ? 'Hide completed' : 'Show completed',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (filtered.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.assignment_turned_in_outlined,
                      size: 64,
                      color: colorScheme.outline,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      widget.assignments.isEmpty
                          ? 'No assignments yet'
                          : 'No matching assignments',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      widget.assignments.isEmpty
                          ? 'Tap "+ Add Assignment" to track your first deadline and sync it to your Calendar app.'
                          : 'Try changing the subject filter or showing completed tasks.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.only(bottom: 96),
            sliver: SliverList.builder(
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final assignment = filtered[index];
                return AssignmentCard(
                  assignment: assignment,
                  tag: _findTag(assignment.subjectId),
                  onToggleComplete: () => widget.onToggleComplete(assignment),
                  onEdit: () => widget.onEdit(assignment),
                  onDelete: () => widget.onDelete(assignment),
                  onSyncToCalendar: () => widget.onSyncToCalendar(assignment),
                  isInAppCalendarOnly: widget.isInAppCalendarOnly,
                );
              },
            ),
          ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _SummaryTile({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
