import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/assignment.dart';
import '../models/subject_tag.dart';

class AssignmentCard extends StatefulWidget {
  final Assignment assignment;
  final SubjectTag? tag;
  final VoidCallback onToggleComplete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onSwipeDelete;
  final ValueChanged<int>? onToggleSubtask;
  final VoidCallback onSyncToCalendar;
  final bool isInAppCalendarOnly;

  const AssignmentCard({
    super.key,
    required this.assignment,
    required this.tag,
    required this.onToggleComplete,
    required this.onEdit,
    required this.onDelete,
    this.onSwipeDelete,
    this.onToggleSubtask,
    required this.onSyncToCalendar,
    this.isInAppCalendarOnly = false,
  });

  @override
  State<AssignmentCard> createState() => _AssignmentCardState();
}

class _AssignmentCardState extends State<AssignmentCard> {
  bool _subtasksExpanded = false;

  String _formatRemaining(DateTime deadline) {
    final now = DateTime.now();
    final diff = deadline.difference(now);

    if (diff.isNegative) {
      final abs = diff.abs();
      if (abs.inDays >= 1) return 'Overdue by ${abs.inDays}d';
      if (abs.inHours >= 1) return 'Overdue by ${abs.inHours}h';
      return 'Overdue';
    }

    if (diff.inDays >= 1) {
      final remHours = diff.inHours % 24;
      return remHours > 0
          ? 'Due in ${diff.inDays}d ${remHours}h'
          : 'Due in ${diff.inDays}d';
    }
    if (diff.inHours >= 1) return 'Due in ${diff.inHours}h';
    if (diff.inMinutes >= 1) return 'Due in ${diff.inMinutes}m';
    return 'Due now';
  }

  @override
  Widget build(BuildContext context) {
    final assignment = widget.assignment;
    final tag = widget.tag;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateText = DateFormat('EEE, MMM d • h:mm a').format(assignment.deadline);
    final tagColor = tag?.color ?? colorScheme.outline;
    final priorityColor = assignment.priority.color;

    Color urgencyColor;
    if (assignment.isCompleted) {
      urgencyColor = Colors.green;
    } else if (assignment.isOverdue) {
      urgencyColor = colorScheme.error;
    } else if (assignment.isDueSoon) {
      urgencyColor = Colors.orange.shade700;
    } else {
      urgencyColor = colorScheme.primary;
    }

    final cardContent = Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: theme.brightness == Brightness.dark ? 0.25 : 0.05,
            ),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: assignment.isOverdue
              ? colorScheme.error.withValues(alpha: 0.5)
              : colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        onTap: widget.onEdit,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              child: Container(
                width: 5,
                color: assignment.isCompleted
                    ? Colors.green.shade400
                    : (tag?.color ?? colorScheme.primary),
              ),
            ),
            Padding(
          padding: const EdgeInsets.fromLTRB(10, 12, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: assignment.isCompleted,
                onChanged: (_) => widget.onToggleComplete(),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              assignment.title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                decoration: assignment.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                                color: assignment.isCompleted
                                    ? colorScheme.onSurfaceVariant
                                    : null,
                              ),
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert, size: 20),
                          onSelected: (value) {
                            switch (value) {
                              case 'calendar':
                                widget.onSyncToCalendar();
                                break;
                              case 'edit':
                                widget.onEdit();
                                break;
                              case 'delete':
                                widget.onDelete();
                                break;
                            }
                          },
                          itemBuilder: (context) => [
                            PopupMenuItem(
                              value: 'calendar',
                              child: Row(
                                children: [
                                  const Icon(Icons.event, size: 18),
                                  const SizedBox(width: 10),
                                  Text(
                                    widget.isInAppCalendarOnly
                                        ? 'View in In-App Calendar'
                                        : (assignment.calendarEventId != null
                                            ? 'Update in Calendar'
                                            : 'Add to Calendar App'),
                                  ),
                                ],
                              ),
                            ),
                            const PopupMenuItem(
                              value: 'edit',
                              child: Row(
                                children: [
                                  Icon(Icons.edit_outlined, size: 18),
                                  SizedBox(width: 10),
                                  Text('Edit'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete_outline,
                                    size: 18,
                                    color: colorScheme.error,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    'Delete',
                                    style: TextStyle(color: colorScheme.error),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (assignment.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        assignment.description.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.schedule,
                          size: 15,
                          color: urgencyColor,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            dateText,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w500,
                              color: assignment.isCompleted
                                  ? colorScheme.onSurfaceVariant
                                  : colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // Priority badge
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: priorityColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.flag,
                                size: 12,
                                color: priorityColor,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                assignment.priority.label,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: priorityColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (tag != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: tagColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: tagColor.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: tagColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  tag.name,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: tagColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: urgencyColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            assignment.isCompleted
                                ? 'Completed'
                                : _formatRemaining(assignment.deadline),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: urgencyColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: widget.onSyncToCalendar,
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: assignment.calendarEventId != null
                                  ? Colors.teal.withValues(alpha: 0.12)
                                  : colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  assignment.calendarEventId != null
                                      ? Icons.event_available
                                      : Icons.calendar_month_outlined,
                                  size: 13,
                                  color: assignment.calendarEventId != null
                                      ? Colors.teal
                                      : colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  widget.isInAppCalendarOnly
                                      ? 'In-App Calendar'
                                      : (assignment.calendarEventId != null
                                          ? 'In Calendar'
                                          : 'Add to Calendar'),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: assignment.calendarEventId != null
                                        ? Colors.teal
                                        : colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    // Subtasks progress bar + expandable mini-checklist
                    if (assignment.subtasks.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setState(
                          () => _subtasksExpanded = !_subtasksExpanded,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    assignment.subtaskProgress >= 1.0
                                        ? Icons.check_circle_outline
                                        : Icons.checklist_outlined,
                                    size: 15,
                                    color: assignment.subtaskProgress >= 1.0
                                        ? Colors.green.shade600
                                        : colorScheme.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Subtasks ${assignment.completedSubtasksCount}/${assignment.subtasks.length}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: assignment.subtaskProgress >= 1.0
                                          ? Colors.green.shade700
                                          : colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '(${(assignment.subtaskProgress * 100).round()}%)',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: assignment.subtaskProgress >= 1.0
                                          ? Colors.green.shade700
                                          : colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const Spacer(),
                                  Icon(
                                    _subtasksExpanded
                                        ? Icons.expand_less
                                        : Icons.expand_more,
                                    size: 18,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: assignment.subtaskProgress,
                                  minHeight: 6,
                                  color: assignment.subtaskProgress >= 1.0
                                      ? Colors.green.shade600
                                      : null,
                                  backgroundColor:
                                      colorScheme.surfaceContainerHighest,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_subtasksExpanded) ...[
                        const SizedBox(height: 4),
                        ...List.generate(assignment.subtasks.length, (i) {
                          final sub = assignment.subtasks[i];
                          return InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: widget.onToggleSubtask == null
                                ? null
                                : () => widget.onToggleSubtask!(i),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: Checkbox(
                                      value: sub.isDone,
                                      visualDensity: VisualDensity.compact,
                                      onChanged: widget.onToggleSubtask == null
                                          ? null
                                          : (_) => widget.onToggleSubtask!(i),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      sub.title,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        decoration: sub.isDone
                                            ? TextDecoration.lineThrough
                                            : null,
                                        color: sub.isDone
                                            ? colorScheme.onSurfaceVariant
                                            : colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
          ],
        ),
      ),
      ),
    );

    final swipeDeleteHandler = widget.onSwipeDelete ?? widget.onDelete;

    return Dismissible(
      key: ValueKey('assignment_${assignment.id ?? assignment.hashCode}'),
      background: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: Colors.green.shade600,
          borderRadius: BorderRadius.circular(20),
        ),
        alignment: Alignment.centerLeft,
        child: Row(
          children: [
            Icon(
              assignment.isCompleted
                  ? Icons.undo_outlined
                  : Icons.check_circle_outline,
              color: Colors.white,
            ),
            const SizedBox(width: 8),
            Text(
              assignment.isCompleted ? 'Mark Pending' : 'Complete',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: colorScheme.error,
          borderRadius: BorderRadius.circular(20),
        ),
        alignment: Alignment.centerRight,
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(
              'Delete',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(width: 8),
            Icon(Icons.delete_outline, color: Colors.white),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          widget.onToggleComplete();
          return false;
        }
        return true;
      },
      onDismissed: (direction) {
        if (direction == DismissDirection.endToStart) {
          swipeDeleteHandler();
        }
      },
      child: cardContent,
    );
  }
}
