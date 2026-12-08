import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/assignment.dart';
import '../models/subject_tag.dart';
import '../widgets/assignment_card.dart';

class CalendarScreen extends StatefulWidget {
  final List<Assignment> assignments;
  final List<SubjectTag> tags;
  final ValueChanged<DateTime> onAddForDate;
  final ValueChanged<Assignment> onToggleComplete;
  final ValueChanged<Assignment> onEdit;
  final ValueChanged<Assignment> onDelete;
  final ValueChanged<Assignment>? onSwipeDelete;
  final void Function(Assignment assignment, int subtaskIndex)? onToggleSubtask;
  final ValueChanged<Assignment> onSyncToCalendar;
  final bool isInAppCalendarOnly;
  final DateTime? focusDate;

  const CalendarScreen({
    super.key,
    required this.assignments,
    required this.tags,
    required this.onAddForDate,
    required this.onToggleComplete,
    required this.onEdit,
    required this.onDelete,
    this.onSwipeDelete,
    this.onToggleSubtask,
    required this.onSyncToCalendar,
    this.isInAppCalendarOnly = false,
    this.focusDate,
  });

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _focusedMonth;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final base = widget.focusDate ?? DateTime.now();
    _focusedMonth = DateTime(base.year, base.month, 1);
    _selectedDay = DateTime(base.year, base.month, base.day);
  }

  @override
  void didUpdateWidget(covariant CalendarScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusDate != null && widget.focusDate != oldWidget.focusDate) {
      final d = widget.focusDate!;
      _focusedMonth = DateTime(d.year, d.month, 1);
      _selectedDay = DateTime(d.year, d.month, d.day);
    }
  }

  SubjectTag? _findTag(int? tagId) {
    if (tagId == null) return null;
    for (final tag in widget.tags) {
      if (tag.id == tagId) return tag;
    }
    return null;
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  List<Assignment> _assignmentsForDay(DateTime day) {
    return widget.assignments
        .where((a) => _isSameDay(a.deadline, day))
        .toList();
  }

  void _previousMonth() {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1, 1);
    });
  }

  void _nextMonth() {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1, 1);
    });
  }

  void _jumpToToday() {
    final now = DateTime.now();
    setState(() {
      _focusedMonth = DateTime(now.year, now.month, 1);
      _selectedDay = DateTime(now.year, now.month, now.day);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final today = DateTime.now();

    final firstWeekday = _focusedMonth.weekday % 7; // Sunday = 0
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final totalCells = firstWeekday + daysInMonth;
    final rowCount = (totalCells / 7).ceil();

    final selectedAssignments = _assignmentsForDay(_selectedDay);

    final isDark = theme.brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF0E0E0E) : Colors.white;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Container(
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: colorScheme.outlineVariant),
              boxShadow: isDark
                  ? null
                  : [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
            ),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
            child: Column(
              children: [
                // Month navigation header
                Row(
                  children: [
                    _CalendarNavButton(
                      icon: Icons.chevron_left_rounded,
                      tooltip: 'Previous month',
                      onTap: _previousMonth,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            DateFormat('MMMM').format(_focusedMonth),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
                            ),
                          ),
                          Text(
                            DateFormat('yyyy').format(_focusedMonth),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    InkWell(
                      onTap: _jumpToToday,
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Today',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _CalendarNavButton(
                      icon: Icons.chevron_right_rounded,
                      tooltip: 'Next month',
                      onTap: _nextMonth,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Weekday headers
                Row(
                  children: const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                      .asMap()
                      .entries
                      .map((entry) {
                    final isWeekend = entry.key == 0 || entry.key == 6;
                    return Expanded(
                      child: Center(
                        child: Text(
                          entry.value,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isWeekend
                                ? colorScheme.primary.withValues(alpha: 0.8)
                                : colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 8),
                // Month grid
                Column(
                  children: List.generate(rowCount, (row) {
                    return Row(
                      children: List.generate(7, (col) {
                        final cellIndex = row * 7 + col;
                        final dayNum = cellIndex - firstWeekday + 1;
                        if (dayNum < 1 || dayNum > daysInMonth) {
                          return const Expanded(child: SizedBox(height: 44));
                        }
                        final date = DateTime(
                          _focusedMonth.year,
                          _focusedMonth.month,
                          dayNum,
                        );
                        final isSelected = _isSameDay(date, _selectedDay);
                        final isToday = _isSameDay(date, today);
                        final dayTasks = _assignmentsForDay(date);

                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedDay = date),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              height: 44,
                              margin: const EdgeInsets.all(2.5),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? colorScheme.primary
                                    : isToday
                                        ? colorScheme.primary
                                            .withValues(alpha: 0.14)
                                        : Colors.transparent,
                                borderRadius: BorderRadius.circular(14),
                                border: !isSelected && isToday
                                    ? Border.all(
                                        color: colorScheme.primary
                                            .withValues(alpha: 0.55),
                                        width: 1.2,
                                      )
                                    : null,
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: colorScheme.primary
                                              .withValues(alpha: 0.3),
                                          blurRadius: 8,
                                          offset: const Offset(0, 3),
                                        ),
                                      ]
                                    : null,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$dayNum',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: isSelected || isToday
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? colorScheme.onPrimary
                                          : isToday
                                              ? colorScheme.primary
                                              : null,
                                    ),
                                  ),
                                  if (dayTasks.isNotEmpty) ...[
                                    const SizedBox(height: 3),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: dayTasks.take(3).map((task) {
                                        final tag = _findTag(task.subjectId);
                                        final dotColor = isSelected
                                            ? colorScheme.onPrimary
                                            : (tag?.color ??
                                                colorScheme.primary);
                                        return Container(
                                          width: 5,
                                          height: 5,
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 1.2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: dotColor,
                                            shape: BoxShape.circle,
                                          ),
                                        );
                                      }).toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
        // Selected day header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
          child: Row(
            children: [
              Text(
                DateFormat('EEEE, MMM d').format(_selectedDay),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (selectedAssignments.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${selectedAssignments.length}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const Spacer(),
              FilledButton.tonalIcon(
                onPressed: () => widget.onAddForDate(_selectedDay),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Add for Day'),
              ),
            ],
          ),
        ),
        Expanded(
          child: selectedAssignments.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 72),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: colorScheme.primary.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.event_available_rounded,
                            size: 30,
                            color: colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No deadlines on this day',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 164),
                  itemCount: selectedAssignments.length,
                  itemBuilder: (context, index) {
                    final assignment = selectedAssignments[index];
                    return AssignmentCard(
                      assignment: assignment,
                      tag: _findTag(assignment.subjectId),
                      onToggleComplete: () =>
                          widget.onToggleComplete(assignment),
                      onEdit: () => widget.onEdit(assignment),
                      onDelete: () => widget.onDelete(assignment),
                      onSwipeDelete: widget.onSwipeDelete == null
                          ? null
                          : () => widget.onSwipeDelete!(assignment),
                      onToggleSubtask: widget.onToggleSubtask == null
                          ? null
                          : (i) => widget.onToggleSubtask!(assignment, i),
                      onSyncToCalendar: () =>
                          widget.onSyncToCalendar(assignment),
                      isInAppCalendarOnly: widget.isInAppCalendarOnly,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _CalendarNavButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CalendarNavButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 22, color: colorScheme.onSurface),
        ),
      ),
    );
  }
}
