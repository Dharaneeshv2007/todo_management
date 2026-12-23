import 'package:flutter/material.dart';

import '../controllers/todo_controller.dart';
import '../models/task_activity_event.dart';
import '../models/todo.dart';
import '../repositories/todo_repository.dart';

class TaskHistoryScreen extends StatelessWidget {
  const TaskHistoryScreen({super.key, required this.controller});

  final TodoController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => DefaultTabController(
        length: 3,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Task history'),
            bottom: const TabBar(
              tabs: [
                Tab(text: 'Archive'),
                Tab(text: 'Trash'),
                Tab(text: 'Activity'),
              ],
            ),
          ),
          body: TabBarView(
            children: [_archive(context), _trash(context), _activity()],
          ),
        ),
      ),
    );
  }

  Widget _archive(BuildContext context) {
    final tasks = controller.archivedTodos;
    if (tasks.isEmpty) {
      return const Center(child: Text('No archived tasks.'));
    }
    return ListView(
      children: tasks.map((task) {
        return ListTile(
          leading: const Icon(Icons.archive_outlined),
          title: Text(task.title),
          subtitle: Text(_taskDetails(task)),
          trailing: PopupMenuButton<String>(
            tooltip: 'Archived task actions',
            onSelected: (action) {
              if (action == 'restore') {
                _runSafely(
                  context,
                  () => controller.restoreArchivedTask(task.id),
                );
              } else {
                _confirmPermanentDelete(context, task);
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'restore', child: Text('Restore')),
              PopupMenuItem(value: 'delete', child: Text('Delete permanently')),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _trash(BuildContext context) {
    final tasks = controller.deletedTodos;
    if (tasks.isEmpty) {
      return const Center(child: Text('Trash is empty.'));
    }
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () => _confirmEmptyTrash(context),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Empty trash'),
          ),
        ),
        Expanded(
          child: ListView(
            children: tasks.map((task) {
              final deletedAt = controller.deletedAt(task.id);
              return ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(task.title),
                subtitle: Text(
                  '${task.description.isEmpty ? task.status.label : task.description}'
                  '${deletedAt == null ? '' : '\nDeleted ${_dateTime(deletedAt)}'}'
                  '\n${_taskDetails(task)}',
                ),
                isThreeLine: true,
                trailing: PopupMenuButton<String>(
                  tooltip: 'Trashed task actions',
                  onSelected: (action) {
                    if (action == 'restore') {
                      _runSafely(
                        context,
                        () => controller.restoreDeletedTask(task.id),
                      );
                    } else {
                      _confirmPermanentDelete(context, task);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(value: 'restore', child: Text('Restore')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Delete permanently'),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _activity() {
    final events = controller.activityHistory;
    if (events.isEmpty) {
      return const Center(child: Text('No task activity yet.'));
    }
    return ListView(
      children: events.map((event) {
        return ListTile(
          leading: Icon(_icon(event.type)),
          title: Text(event.type.label),
          subtitle: Text(
            '${event.taskTitle} · ${_dateTime(event.occurredAt)}'
            '${event.details == null ? '' : '\n${event.details}'}',
          ),
          isThreeLine: event.details != null,
        );
      }).toList(),
    );
  }

  Future<void> _confirmPermanentDelete(BuildContext context, Todo task) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete permanently?'),
        content: Text(
          '"${task.title}" and its subtasks will be removed permanently. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _runSafely(
        context,
        () => controller.permanentlyDeleteTask(task.id),
      );
    }
  }

  Future<void> _confirmEmptyTrash(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Empty trash?'),
        content: const Text(
          'All trashed tasks and their subtasks will be permanently deleted. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Empty trash'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _runSafely(context, controller.emptyTrash);
    }
  }

  IconData _icon(TaskActivityType type) => switch (type) {
    TaskActivityType.created => Icons.add_task,
    TaskActivityType.edited => Icons.edit_outlined,
    TaskActivityType.priorityChanged => Icons.flag_outlined,
    TaskActivityType.dueDateChanged => Icons.event_outlined,
    TaskActivityType.completed => Icons.task_alt,
    TaskActivityType.reopened => Icons.replay,
    TaskActivityType.archived => Icons.archive_outlined,
    TaskActivityType.unarchived => Icons.unarchive_outlined,
    TaskActivityType.movedToTrash => Icons.delete_outline,
    TaskActivityType.restoredFromTrash => Icons.restore,
    TaskActivityType.permanentlyDeleted => Icons.delete_forever_outlined,
  };

  String _dateTime(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')} '
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')}';

  String _taskDetails(Todo task) {
    final categoryId = task.categoryId ?? task.category.name;
    final category =
        controller.categories
            .where((item) => item.id == categoryId)
            .firstOrNull
            ?.name ??
        task.category.label;
    final project = controller.projects
        .where((item) => item.id == task.projectId)
        .firstOrNull
        ?.name;
    return [
      task.completed ? 'Completed' : task.status.label,
      task.priority.label,
      category,
      if (task.dueDate != null) 'Due ${_date(task.dueDate!)}',
      ?project,
      if (task.subtasks.isNotEmpty) '${task.subtasks.length} subtasks',
      if (task.tags.isNotEmpty) task.tags.map((tag) => '#$tag').join(' '),
    ].join(' · ');
  }

  String _date(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  Future<void> _runSafely(
    BuildContext context,
    Future<void> Function() operation,
  ) async {
    try {
      await operation();
    } on TodoRepositoryException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on ArgumentError catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message?.toString() ?? 'Invalid task action.'),
          ),
        );
      }
    }
  }
}
