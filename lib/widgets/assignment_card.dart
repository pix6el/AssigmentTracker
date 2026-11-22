import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/assignment.dart';
import '../models/subject_tag.dart';

class AssignmentCard extends StatelessWidget {
  final Assignment assignment;
  final SubjectTag? tag;
  final VoidCallback onToggleComplete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onSyncToCalendar;
  final bool isInAppCalendarOnly;

  const AssignmentCard({
    super.key,
    required this.assignment,
    required this.tag,
    required this.onToggleComplete,
    required this.onEdit,
    required this.onDelete,
    required this.onSyncToCalendar,
    this.isInAppCalendarOnly = false,
  });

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
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final dateText = DateFormat('EEE, MMM d • h:mm a').format(assignment.deadline);
    final tagColor = tag?.color ?? colorScheme.outline;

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

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: assignment.isOverdue
              ? colorScheme.error.withValues(alpha: 0.5)
              : colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 10, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: assignment.isCompleted,
                onChanged: (_) => onToggleComplete(),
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
                                onSyncToCalendar();
                                break;
                              case 'edit':
                                onEdit();
                                break;
                              case 'delete':
                                onDelete();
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
                                    isInAppCalendarOnly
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
                                  tag!.name,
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
                          onTap: onSyncToCalendar,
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
                                  isInAppCalendarOnly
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
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
