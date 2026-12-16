import 'todo.dart';
import 'todo_category.dart';
import 'todo_priority.dart';

class TodoInput {
  TodoInput({
    required String title,
    required String description,
    this.priority = TodoPriority.medium,
    this.category = TodoCategory.general,
    this.dueDate,
  }) : title = title.trim(),
       description = description.trim() {
    if (this.title.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Todo title cannot be empty.');
    }
  }

  factory TodoInput.fromTodo(Todo todo) {
    return TodoInput(
      title: todo.title,
      description: todo.description,
      priority: todo.priority,
      category: todo.category,
      dueDate: todo.dueDate,
    );
  }

  final String title;
  final String description;
  final TodoPriority priority;
  final TodoCategory category;
  final DateTime? dueDate;
}
