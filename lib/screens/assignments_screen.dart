import 'package:flutter/material.dart';

import '../models/assignment.dart';
import '../models/subject_tag.dart';
import '../widgets/assignment_card.dart';

enum AssignmentSortBy {
  dueDate('Due Date'),
  priority('Priority'),
  subject('Subject');

  final String label;
  const AssignmentSortBy(this.label);
}

class AssignmentsScreen extends StatefulWidget {
  final List<Assignment> assignments;
  final List<SubjectTag> tags;
  final ValueChanged<Assignment> onToggleComplete;
  final ValueChanged<Assignment> onEdit;
  final ValueChanged<Assignment> onDelete;
  final ValueChanged<Assignment>? onSwipeDelete;
  final void Function(Assignment assignment, int subtaskIndex)? onToggleSubtask;
  final ValueChanged<Assignment> onSyncToCalendar;
  final bool isInAppCalendarOnly;

  const AssignmentsScreen({
    super.key,
    required this.assignments,
    required this.tags,
    required this.onToggleComplete,
    required this.onEdit,
    required this.onDelete,
    this.onSwipeDelete,
    this.onToggleSubtask,
    required this.onSyncToCalendar,
    this.isInAppCalendarOnly = false,
  });

  @override
  State<AssignmentsScreen> createState() => _AssignmentsScreenState();
}

class _AssignmentsScreenState extends State<AssignmentsScreen> {
  final _searchController = TextEditingController();
  String _searchQuery = '';
  int? _selectedTagId;
  bool _showCompleted = true;
  AssignmentSortBy _sortBy = AssignmentSortBy.dueDate;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  SubjectTag? _findTag(int? tagId) {
    if (tagId == null) return null;
    for (final tag in widget.tags) {
      if (tag.id == tagId) return tag;
    }
    return null;
  }

  bool _matchesQuery(Assignment a, String query) {
    if (query.isEmpty) return true;
    final lower = query.toLowerCase();
    if (a.title.toLowerCase().contains(lower)) return true;
    if (a.description.toLowerCase().contains(lower)) return true;
    final tag = _findTag(a.subjectId);
    if (tag != null && tag.name.toLowerCase().contains(lower)) return true;
    if (a.priority.label.toLowerCase().contains(lower)) return true;
    for (final sub in a.subtasks) {
      if (sub.title.toLowerCase().contains(lower)) return true;
    }
    return false;
  }

  int _compareAssignments(Assignment a, Assignment b) {
    // Always keep incomplete tasks above completed ones
    if (a.isCompleted != b.isCompleted) {
      return a.isCompleted ? 1 : -1;
    }
    switch (_sortBy) {
      case AssignmentSortBy.dueDate:
        return a.deadline.compareTo(b.deadline);
      case AssignmentSortBy.priority:
        final pCmp = a.priority.sortRank.compareTo(b.priority.sortRank);
        if (pCmp != 0) return pCmp;
        return a.deadline.compareTo(b.deadline);
      case AssignmentSortBy.subject:
        final aName = (_findTag(a.subjectId)?.name ?? 'zzz').toLowerCase();
        final bName = (_findTag(b.subjectId)?.name ?? 'zzz').toLowerCase();
        final sCmp = aName.compareTo(bName);
        if (sCmp != 0) return sCmp;
        return a.deadline.compareTo(b.deadline);
    }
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
      if (!_matchesQuery(a, _searchQuery)) {
        return false;
      }
      return true;
    }).toList()
      ..sort(_compareAssignments);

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
        // Search bar
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _searchQuery = value.trim()),
              decoration: InputDecoration(
                hintText: 'Search assignments, notes, or subtasks...',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      ),
                isDense: true,
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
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
            padding: const EdgeInsets.fromLTRB(16, 2, 12, 4),
            child: Row(
              children: [
                Text(
                  '${filtered.length} assignment${filtered.length == 1 ? '' : 's'}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                PopupMenuButton<AssignmentSortBy>(
                  tooltip: 'Sort assignments',
                  initialValue: _sortBy,
                  onSelected: (value) => setState(() => _sortBy = value),
                  itemBuilder: (context) => AssignmentSortBy.values
                      .map(
                        (s) => PopupMenuItem<AssignmentSortBy>(
                          value: s,
                          child: Row(
                            children: [
                              Icon(
                                _sortBy == s
                                    ? Icons.check
                                    : Icons.sort,
                                size: 18,
                                color: _sortBy == s
                                    ? colorScheme.primary
                                    : colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 10),
                              Text('Sort by ${s.label}'),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sort,
                          size: 16,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _sortBy.label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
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
                    _showCompleted ? 'Hide done' : 'Show done',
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
                          ? 'Tap "+ Add Assignment" to track your first deadline.'
                          : 'Try clearing the search, changing the subject filter, or showing completed tasks.',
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
                  onSwipeDelete: widget.onSwipeDelete == null
                      ? null
                      : () => widget.onSwipeDelete!(assignment),
                  onToggleSubtask: widget.onToggleSubtask == null
                      ? null
                      : (i) => widget.onToggleSubtask!(assignment, i),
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
