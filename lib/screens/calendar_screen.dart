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

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Row(
            children: [
              IconButton(
                onPressed: _previousMonth,
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Previous month',
              ),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(_focusedMonth),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton(
                onPressed: _jumpToToday,
                child: const Text('Today'),
              ),
              IconButton(
                onPressed: _nextMonth,
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Next month',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: const ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                .map(
                  (d) => Expanded(
                    child: Center(
                      child: Text(
                        d,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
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
                      child: Container(
                        height: 46,
                        margin: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? colorScheme.primary
                              : isToday
                                  ? colorScheme.primaryContainer
                                  : null,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              '$dayNum',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: isSelected || isToday
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                                color: isSelected
                                    ? colorScheme.onPrimary
                                    : isToday
                                        ? colorScheme.onPrimaryContainer
                                        : null,
                              ),
                            ),
                            if (dayTasks.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: dayTasks.take(3).map((task) {
                                  final tag = _findTag(task.subjectId);
                                  final dotColor = isSelected
                                      ? colorScheme.onPrimary
                                      : (tag?.color ?? colorScheme.primary);
                                  return Container(
                                    width: 5,
                                    height: 5,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 1,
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
        ),
        const Divider(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                DateFormat('EEEE, MMM d').format(_selectedDay),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton.icon(
                onPressed: () => widget.onAddForDate(_selectedDay),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add for Day'),
              ),
            ],
          ),
        ),
        Expanded(
          child: selectedAssignments.isEmpty
              ? Center(
                  child: Text(
                    'No deadlines on this day',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 96),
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
