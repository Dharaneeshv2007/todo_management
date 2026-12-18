import 'package:flutter/material.dart';

import '../controllers/todo_controller.dart';
import '../models/task_category.dart';
import '../models/todo_project.dart';
import '../models/todo_tag.dart';
import '../repositories/todo_repository.dart';
import '../widgets/task_metadata_icon.dart';

class TaskManagementScreen extends StatelessWidget {
  const TaskManagementScreen({super.key, required this.controller});

  final TodoController controller;

  static const _colors = [
    0xFF6750A4,
    0xFF006A60,
    0xFF386A20,
    0xFFBA1A1A,
    0xFF7D5260,
    0xFF625B71,
    0xFF005DBA,
    0xFF8C5000,
  ];
  static const _icons = [
    0xe8b8,
    0xe88a,
    0xe8f9,
    0xe7fd,
    0xe80c,
    0xe3f3,
    0xe59c,
    0xe8b5,
  ];

  Future<void> _showError(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } on TodoRepositoryException catch (error) {
      if (context.mounted) _message(context, error.message);
    } on ArgumentError catch (error) {
      if (context.mounted) {
        _message(context, error.message?.toString() ?? 'Invalid details.');
      }
    }
  }

  void _message(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _editProject(
    BuildContext context, [
    TodoProject? project,
  ]) async {
    final result = await showDialog<_ProjectDraft>(
      context: context,
      builder: (context) =>
          _ProjectDialog(project: project, colors: _colors, icons: _icons),
    );
    if (result == null || !context.mounted) return;
    await _showError(context, () async {
      if (project == null) {
        await controller.createProject(
          name: result.name,
          description: result.description,
          colorValue: result.colorValue,
          iconCodePoint: result.iconCodePoint,
          deadline: result.deadline,
        );
      } else {
        controller.updateProject(
          project.id,
          project.copyWith(
            name: result.name,
            description: result.description,
            colorValue: result.colorValue,
            iconCodePoint: result.iconCodePoint,
            deadline: result.deadline,
            clearDeadline: result.deadline == null,
          ),
        );
      }
    });
  }

  Future<void> _deleteProject(BuildContext context, TodoProject project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete project?'),
        content: Text(
          'Tasks in "${project.name}" will be kept and unassigned from this project.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete project'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _showError(context, () => controller.deleteProject(project.id));
    }
  }

  Future<void> _editCategory(
    BuildContext context, [
    TaskCategory? category,
  ]) async {
    final result = await showDialog<_CategoryDraft>(
      context: context,
      builder: (context) =>
          _CategoryDialog(category: category, colors: _colors, icons: _icons),
    );
    if (result == null || !context.mounted) return;
    await _showError(context, () async {
      if (category == null) {
        controller.createCategory(
          name: result.name,
          colorValue: result.colorValue,
          iconCodePoint: result.iconCodePoint,
        );
      } else {
        controller.updateCategory(
          category.id,
          category.copyWith(
            name: result.name,
            colorValue: result.colorValue,
            iconCodePoint: result.iconCodePoint,
          ),
        );
      }
    });
  }

  Future<void> _createTag(BuildContext context, [TodoTag? tag]) async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(
        title: tag == null ? 'Create tag' : 'Edit tag',
        initialValue: tag?.name ?? '',
      ),
    );
    if (name == null || !context.mounted) return;
    await _showError(context, () async {
      if (tag == null) {
        controller.createTag(name);
      } else {
        await controller.updateTag(tag.id, name);
      }
    });
  }

  Future<void> _deleteCategory(
    BuildContext context,
    TaskCategory category,
  ) async {
    await _showError(context, () async {
      controller.deleteCategory(category.id);
    });
  }

  Future<void> _deleteTag(BuildContext context, TodoTag tag) async {
    await _showError(context, () => controller.deleteTag(tag.id));
  }

  String _date(DateTime? date) => date == null
      ? 'No deadline'
      : 'Due ${date.day}/${date.month}/${date.year}';

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Manage tasks'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Projects', icon: Icon(Icons.folder_outlined)),
                Tab(text: 'Categories', icon: Icon(Icons.category_outlined)),
                Tab(text: 'Tags', icon: Icon(Icons.sell_outlined)),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _projectsView(context),
              _categoriesView(context),
              _tagsView(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _projectsView(BuildContext context) {
    final projects = controller.projects;
    if (projects.isEmpty) {
      return _empty(
        'Create a project to group related tasks.',
        'Create project',
        () => _editProject(context),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: () => _editProject(context),
            icon: const Icon(Icons.add),
            label: const Text('New project'),
          ),
        ),
        ...projects.map((project) {
          final total = project.taskCount(controller.todos);
          final completed = project.completedTaskCount(controller.todos);
          final pending = project.pendingTaskCount(controller.todos);
          final progress = project.progress(controller.todos);
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Color(
                  project.colorValue,
                ).withValues(alpha: 0.15),
                child: Icon(
                  taskMetadataIcon(project.iconCodePoint),
                  color: Color(project.colorValue),
                ),
              ),
              title: Text(
                project.isArchived
                    ? '${project.name} (Archived)'
                    : project.name,
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (project.description.isNotEmpty) Text(project.description),
                  Text(
                    '$total tasks · $completed completed · $pending pending · '
                    '${(progress * 100).round()}% complete · ${_date(project.deadline)}',
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: progress),
                ],
              ),
              isThreeLine: true,
              trailing: PopupMenuButton<String>(
                tooltip: 'Project actions',
                onSelected: (action) {
                  switch (action) {
                    case 'edit':
                      _editProject(context, project);
                    case 'archive':
                      controller.archiveProject(
                        project.id,
                        !project.isArchived,
                      );
                    case 'delete':
                      _deleteProject(context, project);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(project.isArchived ? 'Unarchive' : 'Archive'),
                  ),
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _categoriesView(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: () => _editCategory(context),
            icon: const Icon(Icons.add),
            label: const Text('New category'),
          ),
        ),
        ...controller.categories.map((category) {
          final count = controller.categoryTaskCount(category.id);
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: Color(
                  category.colorValue,
                ).withValues(alpha: 0.15),
                child: Icon(
                  taskMetadataIcon(category.iconCodePoint),
                  color: Color(category.colorValue),
                ),
              ),
              title: Text(category.name),
              subtitle: Text(
                '$count task${count == 1 ? '' : 's'}'
                '${category.isBuiltIn ? ' · Predefined' : ''}',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Edit category',
                    onPressed: () => _editCategory(context, category),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  if (category.id != 'general')
                    IconButton(
                      tooltip: count > 0
                          ? 'Reassign tasks before deleting'
                          : 'Delete category',
                      onPressed: count > 0
                          ? null
                          : () => _deleteCategory(context, category),
                      icon: const Icon(Icons.delete_outline),
                    ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _tagsView(BuildContext context) {
    final tags = controller.tags;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: () => _createTag(context),
            icon: const Icon(Icons.add),
            label: const Text('New tag'),
          ),
        ),
        if (tags.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Text('Create tags to label and filter tasks.'),
          ),
        ...tags.map(
          (tag) => Card(
            child: ListTile(
              leading: const Icon(Icons.sell_outlined),
              title: Text(tag.name),
              subtitle: Text('${controller.taskCountForTag(tag.id)} task(s)'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Edit tag',
                    onPressed: () => _createTag(context, tag),
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Delete tag and remove it from tasks',
                    onPressed: () => _deleteTag(context, tag),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _empty(String message, String action, VoidCallback onPressed) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          const SizedBox(height: 12),
          FilledButton(onPressed: onPressed, child: Text(action)),
        ],
      ),
    );
  }
}

class _ProjectDraft {
  const _ProjectDraft({
    required this.name,
    required this.description,
    required this.colorValue,
    required this.iconCodePoint,
    required this.deadline,
  });

  final String name;
  final String description;
  final int colorValue;
  final int iconCodePoint;
  final DateTime? deadline;
}

class _CategoryDraft {
  const _CategoryDraft({
    required this.name,
    required this.colorValue,
    required this.iconCodePoint,
  });

  final String name;
  final int colorValue;
  final int iconCodePoint;
}

class _ProjectDialog extends StatefulWidget {
  const _ProjectDialog({
    required this.project,
    required this.colors,
    required this.icons,
  });

  final TodoProject? project;
  final List<int> colors;
  final List<int> icons;

  @override
  State<_ProjectDialog> createState() => _ProjectDialogState();
}

class _ProjectDialogState extends State<_ProjectDialog> {
  late final TextEditingController _name;
  late final TextEditingController _description;
  late int _color;
  late int _icon;
  DateTime? _deadline;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.project?.name);
    _description = TextEditingController(text: widget.project?.description);
    _color = widget.project?.colorValue ?? widget.colors.first;
    _icon = widget.project?.iconCodePoint ?? widget.icons.first;
    _deadline = widget.project?.deadline;
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (date != null && mounted) setState(() => _deadline = date);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.project == null ? 'Create project' : 'Edit project'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Name'),
          ),
          TextField(
            controller: _description,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
          _metadataSelectors(
            context,
            colors: widget.colors,
            icons: widget.icons,
            color: _color,
            icon: _icon,
            onColor: (value) => setState(() => _color = value),
            onIcon: (value) => setState(() => _icon = value),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              _deadline == null
                  ? 'No deadline'
                  : 'Deadline ${_deadline!.day}/${_deadline!.month}/${_deadline!.year}',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Clear deadline',
                  onPressed: _deadline == null
                      ? null
                      : () => setState(() => _deadline = null),
                  icon: const Icon(Icons.clear),
                ),
                IconButton(
                  tooltip: 'Set deadline',
                  onPressed: _pickDeadline,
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
      FilledButton(
        onPressed: () {
          if (_name.text.trim().isEmpty) return;
          Navigator.pop(
            context,
            _ProjectDraft(
              name: _name.text.trim(),
              description: _description.text.trim(),
              colorValue: _color,
              iconCodePoint: _icon,
              deadline: _deadline,
            ),
          );
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _CategoryDialog extends StatefulWidget {
  const _CategoryDialog({
    required this.category,
    required this.colors,
    required this.icons,
  });

  final TaskCategory? category;
  final List<int> colors;
  final List<int> icons;

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController _name;
  late int _color;
  late int _icon;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.category?.name);
    _color = widget.category?.colorValue ?? widget.colors.first;
    _icon = widget.category?.iconCodePoint ?? widget.icons.first;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.category == null ? 'Create category' : 'Edit category'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        _metadataSelectors(
          context,
          colors: widget.colors,
          icons: widget.icons,
          color: _color,
          icon: _icon,
          onColor: (value) => setState(() => _color = value),
          onIcon: (value) => setState(() => _icon = value),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (_name.text.trim().isEmpty) return;
          Navigator.pop(
            context,
            _CategoryDraft(
              name: _name.text.trim(),
              colorValue: _color,
              iconCodePoint: _icon,
            ),
          );
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initialValue});

  final String title;
  final String initialValue;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final TextEditingController _name;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _name,
      autofocus: true,
      decoration: const InputDecoration(labelText: 'Name'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _name.text.trim()),
        child: const Text('Save'),
      ),
    ],
  );
}

Widget _metadataSelectors(
  BuildContext context, {
  required List<int> colors,
  required List<int> icons,
  required int color,
  required int icon,
  required ValueChanged<int> onColor,
  required ValueChanged<int> onIcon,
}) {
  return Column(
    children: [
      DropdownButtonFormField<int>(
        initialValue: color,
        decoration: const InputDecoration(labelText: 'Color'),
        items: colors
            .map(
              (value) => DropdownMenuItem(
                value: value,
                child: Row(
                  children: [
                    CircleAvatar(radius: 10, backgroundColor: Color(value)),
                    const SizedBox(width: 8),
                    Text('#${value.toRadixString(16).substring(2)}'),
                  ],
                ),
              ),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) onColor(value);
        },
      ),
      DropdownButtonFormField<int>(
        initialValue: icon,
        decoration: const InputDecoration(labelText: 'Icon'),
        items: icons
            .map(
              (value) => DropdownMenuItem(
                value: value,
                child: Icon(
                  taskMetadataIcon(value),
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) onIcon(value);
        },
      ),
    ],
  );
}
