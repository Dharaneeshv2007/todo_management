import 'package:flutter/material.dart';

import '../models/todo.dart';
import '../models/task_category.dart';
import '../models/todo_priority.dart';
import '../models/todo_project.dart';
import '../models/todo_status.dart';
import '../services/scheduling_service.dart';
import 'task_metadata_icon.dart';

enum TodoCardAction {
  duplicate,
  reschedule,
  addNote,
  important,
  favourite,
  pin,
  archive,
  delete,
}

class TodoCard extends StatelessWidget {
  const TodoCard({
    super.key,
    required this.todo,
    this.categoryInfo,
    this.projectInfo,
    required this.onTap,
    required this.onDelete,
    required this.onCompleted,
    required this.onAction,
    required this.onPriorityChanged,
    this.selectionMode = false,
    this.selected = false,
    this.onSelectionChanged,
  });

  final Todo todo;
  final TaskCategory? categoryInfo;
  final TodoProject? projectInfo;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final ValueChanged<bool?> onCompleted;
  final ValueChanged<TodoCardAction> onAction;
  final ValueChanged<TodoPriority> onPriorityChanged;
  final bool selectionMode;
  final bool selected;
  final ValueChanged<bool?>? onSelectionChanged;

  String _date(DateTime value) => '${value.day}/${value.month}/${value.year}';

  String _time(Duration value) {
    final hour = value.inHours;
    final minute = value.inMinutes % 60;
    final suffix = hour >= 12 ? 'PM' : 'AM';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;
    return '$displayHour:${minute.toString().padLeft(2, '0')} $suffix';
  }

  String _dateTime(DateTime value) {
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    final suffix = value.hour >= 12 ? 'PM' : 'AM';
    return '${_date(value)} $hour:${value.minute.toString().padLeft(2, '0')} $suffix';
  }

  @override
  Widget build(BuildContext context) {
    final overdue = const SchedulingService().isOverdue(todo, DateTime.now());

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: ListTile(
        leading: selectionMode
            ? Checkbox(value: selected, onChanged: onSelectionChanged)
            : Checkbox(
                value: todo.completed,
                onChanged: todo.status == TodoStatus.cancelled
                    ? null
                    : onCompleted,
              ),
        title: Row(
          children: [
            if (todo.isPinned)
              const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Icon(Icons.push_pin, size: 16),
              ),
            Expanded(
              child: Text(
                todo.title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  decoration: todo.completed
                      ? TextDecoration.lineThrough
                      : TextDecoration.none,
                ),
              ),
            ),
            if (todo.isImportant)
              const Icon(Icons.flag, color: Colors.deepOrange, size: 18),
            if (todo.isFavourite)
              const Icon(Icons.star, color: Colors.amber, size: 18),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (todo.description.isNotEmpty)
                Text(
                  todo.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              if (todo.subtasks.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Checklist: ${todo.completedSubtaskCount}/${todo.activeSubtaskCount}'
                  ' · ${todo.progressPercentage}%',
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(value: todo.progress),
              ],
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                runSpacing: -8,
                children: [
                  Chip(
                    label: Text(todo.status.label),
                    visualDensity: VisualDensity.compact,
                  ),
                  PopupMenuButton<TodoPriority>(
                    tooltip: 'Change priority',
                    initialValue: todo.priority,
                    onSelected: onPriorityChanged,
                    itemBuilder: (context) => TodoPriority.values
                        .map(
                          (priority) => PopupMenuItem(
                            value: priority,
                            child: Text(priority.label),
                          ),
                        )
                        .toList(),
                    child: Chip(
                      avatar: const Icon(Icons.flag_outlined, size: 16),
                      label: Text(todo.priority.label),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  Chip(
                    avatar: categoryInfo == null
                        ? null
                        : Icon(
                            taskMetadataIcon(categoryInfo!.iconCodePoint),
                            size: 16,
                            color: Color(categoryInfo!.colorValue),
                          ),
                    label: Text(categoryInfo?.name ?? todo.category.label),
                    visualDensity: VisualDensity.compact,
                  ),
                  if (projectInfo != null)
                    Chip(
                      avatar: Icon(
                        taskMetadataIcon(projectInfo!.iconCodePoint),
                        size: 16,
                        color: Color(projectInfo!.colorValue),
                      ),
                      label: Text(projectInfo!.name),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (todo.startDate != null)
                    Chip(
                      label: Text('Starts ${_date(todo.startDate!)}'),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (todo.dueDate != null)
                    Chip(
                      label: Text('Due ${_date(todo.dueDate!)}'),
                      backgroundColor: overdue
                          ? Theme.of(context).colorScheme.errorContainer
                          : null,
                      visualDensity: VisualDensity.compact,
                    ),
                  if (todo.isAllDay)
                    const Chip(
                      label: Text('All day'),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (todo.startTime != null)
                    Chip(
                      label: Text('Start ${_time(todo.startTime!)}'),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (todo.endTime != null)
                    Chip(
                      label: Text('End ${_time(todo.endTime!)}'),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (todo.dueTime != null)
                    Chip(
                      label: Text('Due time ${_time(todo.dueTime!)}'),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (todo.completed && todo.actualCompletedAt != null)
                    Chip(
                      label: Text(
                        'Completed ${_dateTime(todo.actualCompletedAt!)}',
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (todo.recurrenceRule != null)
                    const Chip(
                      avatar: Icon(Icons.repeat, size: 16),
                      label: Text('Recurring'),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (todo.reminders.any((reminder) => reminder.isEnabled))
                    const Chip(
                      avatar: Icon(
                        Icons.notifications_active_outlined,
                        size: 16,
                      ),
                      label: Text('Reminder'),
                      visualDensity: VisualDensity.compact,
                    ),
                  if (todo.estimatedDuration != null)
                    Chip(
                      label: Text('${todo.estimatedDuration!.inMinutes} min'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ...todo.tags.map(
                    (tag) => Chip(
                      label: Text('#$tag'),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
              if (todo.notes != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'Notes: ${todo.notes}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (overdue)
                Text(
                  'Overdue',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.bold,
                  ),
                ),
            ],
          ),
        ),
        trailing: PopupMenuButton<TodoCardAction>(
          tooltip: 'Task actions',
          onSelected: (action) {
            if (action == TodoCardAction.delete) {
              onDelete();
            } else {
              onAction(action);
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: TodoCardAction.duplicate,
              child: Text('Duplicate task'),
            ),
            const PopupMenuItem(
              value: TodoCardAction.reschedule,
              child: Text('Quick reschedule'),
            ),
            const PopupMenuItem(
              value: TodoCardAction.addNote,
              child: Text('Add note'),
            ),
            PopupMenuItem(
              value: TodoCardAction.important,
              child: Text(
                todo.isImportant ? 'Unmark important' : 'Mark important',
              ),
            ),
            PopupMenuItem(
              value: TodoCardAction.favourite,
              child: Text(
                todo.isFavourite ? 'Remove favourite' : 'Mark favourite',
              ),
            ),
            PopupMenuItem(
              value: TodoCardAction.pin,
              child: Text(todo.isPinned ? 'Unpin task' : 'Pin important task'),
            ),
            PopupMenuItem(
              value: TodoCardAction.archive,
              child: Text(todo.isArchived ? 'Unarchive task' : 'Archive task'),
            ),
            const PopupMenuItem(
              value: TodoCardAction.delete,
              child: Text('Delete task'),
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
