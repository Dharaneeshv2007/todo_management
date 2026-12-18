import 'todo.dart';
import 'todo_status.dart';

class TodoProject {
  TodoProject({
    required this.id,
    required String name,
    required String description,
    required this.colorValue,
    required this.iconCodePoint,
    DateTime? deadline,
    this.isArchived = false,
  }) : name = name.trim(),
       description = description.trim(),
       deadline = deadline == null
           ? null
           : DateTime(deadline.year, deadline.month, deadline.day) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Project ID cannot be empty.');
    }
    if (this.name.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Project name cannot be empty.');
    }
  }

  final String id;
  final String name;
  final String description;
  final int colorValue;
  final int iconCodePoint;
  final DateTime? deadline;
  final bool isArchived;

  int taskCount(Iterable<Todo> todos) =>
      todos.where((todo) => todo.projectId == id).length;

  int completedTaskCount(Iterable<Todo> todos) =>
      todos.where((todo) => todo.projectId == id && todo.completed).length;

  int pendingTaskCount(Iterable<Todo> todos) => todos
      .where(
        (todo) =>
            todo.projectId == id &&
            !todo.completed &&
            todo.status != TodoStatus.cancelled,
      )
      .length;

  double progress(Iterable<Todo> todos) {
    final completed = completedTaskCount(todos);
    final active = completed + pendingTaskCount(todos);
    return active == 0 ? 0 : completed / active;
  }

  TodoProject copyWith({
    String? name,
    String? description,
    int? colorValue,
    int? iconCodePoint,
    DateTime? deadline,
    bool? isArchived,
    bool clearDeadline = false,
  }) {
    return TodoProject(
      id: id,
      name: name ?? this.name,
      description: description ?? this.description,
      colorValue: colorValue ?? this.colorValue,
      iconCodePoint: iconCodePoint ?? this.iconCodePoint,
      deadline: clearDeadline ? null : deadline ?? this.deadline,
      isArchived: isArchived ?? this.isArchived,
    );
  }
}
