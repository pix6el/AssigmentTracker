import 'package:flutter/material.dart';

import '../models/assignment.dart';
import '../models/subject_tag.dart';

class TagsScreen extends StatelessWidget {
  final List<SubjectTag> tags;
  final List<Assignment> assignments;
  final VoidCallback onAddTag;
  final ValueChanged<SubjectTag> onEditTag;
  final ValueChanged<SubjectTag> onDeleteTag;

  const TagsScreen({
    super.key,
    required this.tags,
    required this.assignments,
    required this.onAddTag,
    required this.onEditTag,
    required this.onDeleteTag,
  });

  int _countAssignments(int? tagId) {
    if (tagId == null) return 0;
    return assignments.where((a) => a.subjectId == tagId).length;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    if (tags.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.label_outline,
                size: 64,
                color: colorScheme.outline,
              ),
              const SizedBox(height: 12),
              Text(
                'No subject tags yet',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Create subject tags to organize assignments by class or course.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onAddTag,
                icon: const Icon(Icons.add),
                label: const Text('Add Subject Tag'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 164),
      itemCount: tags.length,
      itemBuilder: (context, index) {
        final tag = tags[index];
        final count = _countAssignments(tag.id);

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 5),
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            leading: CircleAvatar(
              backgroundColor: tag.color.withValues(alpha: 0.16),
              child: Icon(Icons.label, color: tag.color),
            ),
            title: Text(
              tag.name,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '$count assignment${count == 1 ? '' : 's'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit tag',
                  onPressed: () => onEditTag(tag),
                ),
                IconButton(
                  icon: Icon(
                    Icons.delete_outline,
                    color: colorScheme.error,
                  ),
                  tooltip: 'Delete tag',
                  onPressed: () => onDeleteTag(tag),
                ),
              ],
            ),
            onTap: () => onEditTag(tag),
          ),
        );
      },
    );
  }
}
