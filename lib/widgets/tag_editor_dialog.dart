import 'package:flutter/material.dart';

import '../models/subject_tag.dart';

Future<SubjectTag?> showTagEditorDialog(
  BuildContext context, {
  SubjectTag? existingTag,
  required List<SubjectTag> allTags,
}) {
  return showDialog<SubjectTag>(
    context: context,
    builder: (context) => _TagEditorDialog(
      existingTag: existingTag,
      allTags: allTags,
    ),
  );
}

class _TagEditorDialog extends StatefulWidget {
  final SubjectTag? existingTag;
  final List<SubjectTag> allTags;

  const _TagEditorDialog({
    this.existingTag,
    required this.allTags,
  });

  @override
  State<_TagEditorDialog> createState() => _TagEditorDialogState();
}

class _TagEditorDialogState extends State<_TagEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late int _selectedColor;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.existingTag?.name ?? '',
    );
    _selectedColor = widget.existingTag?.colorValue ??
        kTagColorPalette[widget.allTags.length % kTagColorPalette.length];
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final trimmed = _nameController.text.trim();
    final result = SubjectTag(
      id: widget.existingTag?.id,
      name: trimmed,
      colorValue: _selectedColor,
    );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingTag != null;

    return AlertDialog(
      title: Text(isEditing ? 'Edit Subject Tag' : 'New Subject Tag'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Subject Name',
                  hintText: 'e.g., Physics, History, Calculus',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Please enter a subject name';
                  }
                  final duplicate = widget.allTags.any(
                    (t) =>
                        t.id != widget.existingTag?.id &&
                        t.name.toLowerCase() == trimmed.toLowerCase(),
                  );
                  if (duplicate) {
                    return 'A tag with this name already exists';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 18),
              Text(
                'Tag Color',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: kTagColorPalette.map((colorVal) {
                  final selected = colorVal == _selectedColor;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedColor = colorVal),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Color(colorVal),
                        shape: BoxShape.circle,
                        border: selected
                            ? Border.all(
                                color: Theme.of(context).colorScheme.onSurface,
                                width: 3,
                              )
                            : null,
                      ),
                      child: selected
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 20,
                            )
                          : null,
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _save,
          child: Text(isEditing ? 'Save Changes' : 'Add Tag'),
        ),
      ],
    );
  }
}
