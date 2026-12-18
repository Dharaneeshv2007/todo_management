import 'todo_category.dart';
import 'todo_priority.dart';
import 'todo_status.dart';
import 'subtask.dart';

class Todo {
  Todo({
    required this.id,
    required String title,
    required String description,
    this.status = TodoStatus.notStarted,
    required this.priority,
    required this.category,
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
    DateTime? lastModified,
    List<Subtask> subtasks = const [],
    this.projectId,
    this.categoryId,
    List<String> tagIds = const [],
  }) : title = title.trim(),
       description = description.trim(),
       startDate = _dateOnly(startDate),
       dueDate = _dateOnly(dueDate),
       notes = _normalizeOptionalText(notes),
       tags = List.unmodifiable(_normalizeTags(tags)),
       tagIds = List.unmodifiable(_normalizeTags(tagIds)),
       subtasks = List.unmodifiable(subtasks),
       isImportant = isImportant || isPinned,
       lastModified = lastModified ?? DateTime.now() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Task ID cannot be empty.');
    }
    if (this.title.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Task title cannot be empty.');
    }
    _validateSchedule(
      startDate: this.startDate,
      dueDate: this.dueDate,
      startTime: startTime,
      endTime: endTime,
      estimatedDuration: estimatedDuration,
    );
    if (startTime != null &&
            (startTime!.isNegative || startTime! >= const Duration(days: 1)) ||
        endTime != null &&
            (endTime!.isNegative || endTime! >= const Duration(days: 1))) {
      throw ArgumentError('Task times must be within one day.');
    }
  }

  final String id;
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
  final List<Subtask> subtasks;
  final String? projectId;
  final String? categoryId;
  final bool isImportant;
  final bool isFavourite;
  final bool isPinned;
  final DateTime lastModified;

  bool get completed => status == TodoStatus.completed;
  int get completedSubtaskCount =>
      subtasks.where((subtask) => subtask.completed).length;
  double get progress =>
      subtasks.isEmpty ? 0 : completedSubtaskCount / subtasks.length;
  int get progressPercentage => (progress * 100).round();

  Todo copyWith({
    String? title,
    String? description,
    TodoStatus? status,
    TodoPriority? priority,
    TodoCategory? category,
    DateTime? startDate,
    DateTime? dueDate,
    Duration? startTime,
    Duration? endTime,
    Duration? estimatedDuration,
    String? notes,
    List<String>? tags,
    bool? isImportant,
    bool? isFavourite,
    bool? isPinned,
    DateTime? lastModified,
    List<Subtask>? subtasks,
    String? projectId,
    String? categoryId,
    List<String>? tagIds,
    bool clearStartDate = false,
    bool clearDueDate = false,
    bool clearStartTime = false,
    bool clearEndTime = false,
    bool clearEstimatedDuration = false,
    bool clearNotes = false,
    bool clearProject = false,
    bool clearCategory = false,
  }) {
    return Todo(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      category: category ?? this.category,
      startDate: clearStartDate ? null : startDate ?? this.startDate,
      dueDate: clearDueDate ? null : dueDate ?? this.dueDate,
      startTime: clearStartTime ? null : startTime ?? this.startTime,
      endTime: clearEndTime ? null : endTime ?? this.endTime,
      estimatedDuration: clearEstimatedDuration
          ? null
          : estimatedDuration ?? this.estimatedDuration,
      notes: clearNotes ? null : notes ?? this.notes,
      tags: tags ?? this.tags,
      tagIds: tagIds ?? this.tagIds,
      subtasks: subtasks ?? this.subtasks,
      projectId: clearProject ? null : projectId ?? this.projectId,
      categoryId: clearCategory ? null : categoryId ?? this.categoryId,
      isImportant: isImportant ?? this.isImportant,
      isFavourite: isFavourite ?? this.isFavourite,
      isPinned: isPinned ?? this.isPinned,
      lastModified: lastModified ?? this.lastModified,
    );
  }

  static void _validateSchedule({
    required DateTime? startDate,
    required DateTime? dueDate,
    required Duration? startTime,
    required Duration? endTime,
    required Duration? estimatedDuration,
  }) {
    if (startDate != null && dueDate != null && dueDate.isBefore(startDate)) {
      throw ArgumentError('Due date cannot be before the start date.');
    }
    if (startTime != null && endTime != null && endTime <= startTime) {
      throw ArgumentError('End time must be after start time.');
    }
    if (estimatedDuration != null && estimatedDuration <= Duration.zero) {
      throw ArgumentError('Estimated duration must be greater than zero.');
    }
  }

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
