import 'todo_priority.dart';
import 'todo_status.dart';

class Subtask {
  Subtask({
    required this.id,
    required String title,
    required String description,
    this.status = TodoStatus.notStarted,
    this.priority = TodoPriority.medium,
    DateTime? dueDate,
  }) : title = title.trim(),
       description = description.trim(),
       dueDate = _dateOnly(dueDate) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Subtask ID cannot be empty.');
    }
    if (this.title.isEmpty) {
      throw ArgumentError.value(
        title,
        'title',
        'Subtask title cannot be empty.',
      );
    }
  }

  final String id;
  final String title;
  final String description;
  final TodoStatus status;
  final TodoPriority priority;
  final DateTime? dueDate;

  bool get completed => status == TodoStatus.completed;

  Subtask copyWith({
    String? title,
    String? description,
    TodoStatus? status,
    TodoPriority? priority,
    DateTime? dueDate,
    bool clearDueDate = false,
  }) {
    return Subtask(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      dueDate: clearDueDate ? null : dueDate ?? this.dueDate,
    );
  }

  static DateTime? _dateOnly(DateTime? value) =>
      value == null ? null : DateTime(value.year, value.month, value.day);
}
