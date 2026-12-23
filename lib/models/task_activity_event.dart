class TaskActivityEvent {
  const TaskActivityEvent({
    required this.taskId,
    required this.taskTitle,
    required this.type,
    required this.occurredAt,
    this.details,
  });

  final String taskId;
  final String taskTitle;
  final TaskActivityType type;
  final DateTime occurredAt;
  final String? details;
}

enum TaskActivityType {
  created('Task created'),
  edited('Task edited'),
  priorityChanged('Priority changed'),
  dueDateChanged('Due date changed'),
  completed('Task completed'),
  reopened('Task reopened'),
  archived('Task archived'),
  unarchived('Task restored from archive'),
  movedToTrash('Task moved to trash'),
  restoredFromTrash('Task restored from trash'),
  permanentlyDeleted('Task permanently deleted');

  const TaskActivityType(this.label);

  final String label;
}
