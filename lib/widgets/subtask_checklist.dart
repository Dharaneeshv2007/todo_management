import 'package:flutter/material.dart';

import '../controllers/todo_controller.dart';
import '../models/checklist_template.dart';
import '../models/subtask.dart';
import '../models/subtask_input.dart';
import '../models/todo.dart';
import '../models/todo_priority.dart';
import '../models/todo_status.dart';
import '../repositories/todo_repository.dart';

class SubtaskChecklist extends StatelessWidget {
  const SubtaskChecklist({
    super.key,
    required this.controller,
    required this.parentId,
  });

  final TodoController controller;
  final String parentId;

  Future<void> _mutate(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on TodoRepositoryException catch (error) {
      if (context.mounted) {
        _showMessage(context, error.message);
      }
    } on RangeError catch (error) {
      if (context.mounted) {
        _showMessage(context, error.message);
      }
    } on ArgumentError catch (error) {
      if (context.mounted) {
        _showMessage(
          context,
          error.message?.toString() ?? 'Invalid checklist operation.',
        );
      }
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addSubtask(BuildContext context, Todo parent) async {
    final input = await showDialog<SubtaskInput>(
      context: context,
      builder: (context) => const _SubtaskEditorDialog(),
    );
    if (input != null && context.mounted) {
      await _mutate(context, () async {
        await controller.addSubtask(parent.id, input);
      });
    }
  }

  Future<void> _editSubtask(
    BuildContext context,
    Todo parent,
    Subtask subtask,
  ) async {
    final input = await showDialog<SubtaskInput>(
      context: context,
      builder: (context) => _SubtaskEditorDialog(subtask: subtask),
    );
    if (input != null && context.mounted) {
      await _mutate(
        context,
        () => controller.updateSubtask(parent.id, subtask.id, input),
      );
    }
  }

  Future<void> _saveTemplate(BuildContext context, Todo parent) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => const _TemplateNameDialog(),
    );
    if (name == null || !context.mounted) {
      return;
    }
    await _mutate(context, () async {
      await controller.saveChecklistTemplate(parent.id, name);
    });
  }

  Future<void> _applyTemplate(
    BuildContext context,
    Todo parent,
    ChecklistTemplate template,
  ) async {
    await _mutate(
      context,
      () => controller.applyChecklistTemplate(parent.id, template.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final parent = controller.todos.firstWhere(
          (todo) => todo.id == parentId,
        );
        final templates = controller.checklistTemplates;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Divider(height: 32),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Checklist',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Add subtask',
                  onPressed: () => _addSubtask(context, parent),
                  icon: const Icon(Icons.add),
                ),
                IconButton(
                  tooltip: 'Save checklist as template',
                  onPressed: parent.subtasks.isEmpty
                      ? null
                      : () => _saveTemplate(context, parent),
                  icon: const Icon(Icons.bookmark_add_outlined),
                ),
                if (templates.isNotEmpty)
                  PopupMenuButton<ChecklistTemplate>(
                    tooltip: 'Apply checklist template',
                    icon: const Icon(Icons.playlist_add),
                    onSelected: (template) =>
                        _applyTemplate(context, parent, template),
                    itemBuilder: (context) => templates
                        .map(
                          (template) => PopupMenuItem(
                            value: template,
                            child: Text(template.name),
                          ),
                        )
                        .toList(),
                  ),
              ],
            ),
            if (parent.subtasks.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No subtasks yet. Add one or apply a template.'),
              )
            else ...[
              Text(
                '${parent.completedSubtaskCount}/${parent.activeSubtaskCount} complete'
                ' · ${parent.progressPercentage}%',
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: parent.progress),
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: parent.subtasks.length,
                onReorderItem: (oldIndex, newIndex) => _mutate(
                  context,
                  () =>
                      controller.reorderSubtasks(parent.id, oldIndex, newIndex),
                ),
                itemBuilder: (context, index) {
                  final subtask = parent.subtasks[index];
                  return ListTile(
                    key: ValueKey(subtask.id),
                    contentPadding: EdgeInsets.zero,
                    leading: Checkbox(
                      value: subtask.completed,
                      onChanged: (value) {
                        if (value != null) {
                          _mutate(
                            context,
                            () => controller.setSubtaskCompleted(
                              parent.id,
                              subtask.id,
                              value,
                            ),
                          );
                        }
                      },
                    ),
                    title: Text(
                      subtask.title,
                      style: TextStyle(
                        decoration: subtask.completed
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                    subtitle: Text(
                      [
                        subtask.priority.label,
                        if (subtask.dueDate != null)
                          'Due ${subtask.dueDate!.day}/${subtask.dueDate!.month}/${subtask.dueDate!.year}',
                        if (subtask.description.isNotEmpty) subtask.description,
                      ].join(' · '),
                    ),
                    onTap: () => _editSubtask(context, parent, subtask),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit subtask',
                          onPressed: () =>
                              _editSubtask(context, parent, subtask),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Delete subtask',
                          onPressed: () => _mutate(
                            context,
                            () =>
                                controller.deleteSubtask(parent.id, subtask.id),
                          ),
                          icon: const Icon(Icons.delete_outline),
                        ),
                        ReorderableDragStartListener(
                          index: index,
                          child: const Icon(Icons.drag_handle),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        );
      },
    );
  }
}

class _SubtaskEditorDialog extends StatefulWidget {
  const _SubtaskEditorDialog({this.subtask});

  final Subtask? subtask;

  @override
  State<_SubtaskEditorDialog> createState() => _SubtaskEditorDialogState();
}

class _SubtaskEditorDialogState extends State<_SubtaskEditorDialog> {
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late TodoPriority _priority;
  late TodoStatus _status;
  DateTime? _dueDate;

  @override
  void initState() {
    super.initState();
    final subtask = widget.subtask;
    _titleController = TextEditingController(text: subtask?.title);
    _descriptionController = TextEditingController(text: subtask?.description);
    _priority = subtask?.priority ?? TodoPriority.medium;
    _status = subtask?.status ?? TodoStatus.notStarted;
    _dueDate = subtask?.dueDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = picked);
    }
  }

  void _save() {
    if (_titleController.text.trim().isEmpty) {
      return;
    }
    try {
      Navigator.pop(
        context,
        SubtaskInput(
          title: _titleController.text,
          description: _descriptionController.text,
          status: _status,
          priority: _priority,
          dueDate: _dueDate,
        ),
      );
    } on ArgumentError catch (error) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.subtask == null ? 'Add subtask' : 'Edit subtask'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _titleController,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            TextField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            DropdownButtonFormField<TodoPriority>(
              initialValue: _priority,
              decoration: const InputDecoration(labelText: 'Priority'),
              items: TodoPriority.values
                  .map(
                    (priority) => DropdownMenuItem(
                      value: priority,
                      child: Text(priority.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _priority = value);
                }
              },
            ),
            DropdownButtonFormField<TodoStatus>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: TodoStatus.values
                  .map(
                    (status) => DropdownMenuItem(
                      value: status,
                      child: Text(status.label),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => _status = value);
                }
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                _dueDate == null
                    ? 'Due date: Not set'
                    : 'Due date: ${_dueDate!.day}/${_dueDate!.month}/${_dueDate!.year}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Clear due date',
                    onPressed: _dueDate == null
                        ? null
                        : () => setState(() => _dueDate = null),
                    icon: const Icon(Icons.clear),
                  ),
                  IconButton(
                    tooltip: 'Set due date',
                    onPressed: _pickDueDate,
                    icon: const Icon(Icons.edit_calendar),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

class _TemplateNameDialog extends StatefulWidget {
  const _TemplateNameDialog();

  @override
  State<_TemplateNameDialog> createState() => _TemplateNameDialogState();
}

class _TemplateNameDialogState extends State<_TemplateNameDialog> {
  final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Save checklist template'),
      content: TextField(
        controller: _nameController,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Template name'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _nameController.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
