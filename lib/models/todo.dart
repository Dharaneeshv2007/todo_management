import 'todo_category.dart';
import 'todo_priority.dart';

class Todo {
  Todo({
    required this.id,
    required String title,
    required String description,
    this.completed = false,
    required this.priority,
    required this.category,
    this.dueDate,
  }) : title = title.trim(),
       description = description.trim() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Todo ID cannot be empty.');
    }
    if (this.title.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Todo title cannot be empty.');
    }
  }

  final String id;
  final String title;
  final String description;
  final bool completed;
  final TodoPriority priority;
  final TodoCategory category;
  final DateTime? dueDate;

  Todo copyWith({
    String? title,
    String? description,
    bool? completed,
    TodoPriority? priority,
    TodoCategory? category,
    DateTime? dueDate,
    bool clearDueDate = false,
  }) {
    return Todo(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      completed: completed ?? this.completed,
      priority: priority ?? this.priority,
      category: category ?? this.category,
      dueDate: clearDueDate ? null : dueDate ?? this.dueDate,
    );
  }
}
