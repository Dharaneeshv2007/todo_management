import 'todo.dart';
import 'todo_category.dart';
import 'todo_priority.dart';
import 'todo_status.dart';

class TodoInput {
  TodoInput({
    required String title,
    required String description,
    this.status = TodoStatus.notStarted,
    this.priority = TodoPriority.medium,
    this.category = TodoCategory.general,
    DateTime? startDate,
    DateTime? dueDate,
    this.startTime,
    this.endTime,
    this.estimatedDuration,
    String? notes,
    List<String> tags = const [],
    bool isImportant = false,
    this.isFavourite = false,
    this.isPinned = false,
    this.projectId,
    this.categoryId,
    List<String> tagIds = const [],
    this.replaceTags = false,
    this.replaceProjectAssignment = false,
  }) : title = title.trim(),
       description = description.trim(),
       startDate = _dateOnly(startDate),
       dueDate = _dateOnly(dueDate),
       notes = _normalizeOptionalText(notes),
       tags = List.unmodifiable(_normalizeTags(tags)),
       tagIds = List.unmodifiable(_normalizeTags(tagIds)),
       isImportant = isImportant || isPinned {
    if (this.title.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Task title cannot be empty.');
    }
    Todo(
      id: 'validation',
      title: this.title,
      description: this.description,
      status: status,
      priority: priority,
      category: category,
      startDate: this.startDate,
      dueDate: this.dueDate,
      startTime: startTime,
      endTime: endTime,
      estimatedDuration: estimatedDuration,
      notes: this.notes,
      tags: this.tags,
      tagIds: this.tagIds,
      projectId: projectId,
      categoryId: categoryId,
      isImportant: this.isImportant,
      isFavourite: isFavourite,
      isPinned: isPinned,
    );
  }

  factory TodoInput.fromTodo(Todo todo) {
    return TodoInput(
      title: todo.title,
      description: todo.description,
      status: todo.status,
      priority: todo.priority,
      category: todo.category,
      startDate: todo.startDate,
      dueDate: todo.dueDate,
      startTime: todo.startTime,
      endTime: todo.endTime,
      estimatedDuration: todo.estimatedDuration,
      notes: todo.notes,
      tags: todo.tags,
      tagIds: todo.tagIds,
      projectId: todo.projectId,
      categoryId: todo.categoryId,
      replaceTags: true,
      replaceProjectAssignment: true,
      isImportant: todo.isImportant,
      isFavourite: todo.isFavourite,
      isPinned: todo.isPinned,
    );
  }

  TodoInput copyWith({
    TodoStatus? status,
    bool? isPinned,
    String? projectId,
    String? categoryId,
    List<String>? tagIds,
    bool? replaceProjectAssignment,
  }) {
    return TodoInput(
      title: title,
      description: description,
      status: status ?? this.status,
      priority: priority,
      category: category,
      startDate: startDate,
      dueDate: dueDate,
      startTime: startTime,
      endTime: endTime,
      estimatedDuration: estimatedDuration,
      notes: notes,
      tags: tags,
      tagIds: tagIds ?? this.tagIds,
      projectId: projectId ?? this.projectId,
      categoryId: categoryId ?? this.categoryId,
      replaceTags: replaceTags,
      replaceProjectAssignment:
          replaceProjectAssignment ?? this.replaceProjectAssignment,
      isImportant: isImportant,
      isFavourite: isFavourite,
      isPinned: isPinned ?? this.isPinned,
    );
  }

  final String title;
  final String description;
  final TodoStatus status;
  final TodoPriority priority;
  final TodoCategory category;
  final DateTime? startDate;
  final DateTime? dueDate;
  final Duration? startTime;
  final Duration? endTime;
  final Duration? estimatedDuration;
  final String? notes;
  final List<String> tags;
  final List<String> tagIds;
  final String? projectId;
  final String? categoryId;
  final bool replaceTags;
  final bool replaceProjectAssignment;
  final bool isImportant;
  final bool isFavourite;
  final bool isPinned;

  static String? _normalizeOptionalText(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static DateTime? _dateOnly(DateTime? value) =>
      value == null ? null : DateTime(value.year, value.month, value.day);

  static List<String> _normalizeTags(List<String> values) {
    final uniqueTags = <String>{};
    for (final value in values) {
      final tag = value.trim();
      if (tag.isNotEmpty) {
        uniqueTags.add(tag);
      }
    }
    return uniqueTags.toList();
  }
}
