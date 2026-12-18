import 'subtask.dart';
import 'todo_priority.dart';
import 'todo_status.dart';

class SubtaskInput {
  SubtaskInput({
    required String title,
    required String description,
    this.status = TodoStatus.notStarted,
    this.priority = TodoPriority.medium,
    DateTime? dueDate,
  }) : title = title.trim(),
       description = description.trim(),
       dueDate = dueDate == null
           ? null
           : DateTime(dueDate.year, dueDate.month, dueDate.day) {
    if (this.title.isEmpty) {
      throw ArgumentError.value(
        title,
        'title',
        'Subtask title cannot be empty.',
      );
    }
  }

  factory SubtaskInput.fromSubtask(Subtask subtask) {
    return SubtaskInput(
      title: subtask.title,
      description: subtask.description,
      status: subtask.status,
      priority: subtask.priority,
      dueDate: subtask.dueDate,
    );
  }

  final String title;
  final String description;
  final TodoStatus status;
  final TodoPriority priority;
  final DateTime? dueDate;
}
