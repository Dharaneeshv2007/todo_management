import 'todo_category.dart';
import 'todo_priority.dart';
import 'todo_status.dart';
import 'eisenhower_quadrant.dart';
import 'subtask.dart';
import 'recurrence_rule.dart';
import 'task_reminder.dart';
import '../services/schedule_validation.dart';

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
    this.dueTime,
    this.endTime,
    this.estimatedDuration,
    this.isAllDay = false,
    this.actualCompletedAt,
    this.recurrenceRule,
    String? recurrenceSeriesId,
    this.occurrenceIndex = 0,
    List<TaskReminder> reminders = const [],
    String? notes,
    List<String> tags = const [],
    bool isImportant = false,
    this.isFavourite = false,
    this.isPinned = false,
    this.isArchived = false,
    this.matrixQuadrant,
    DateTime? createdAt,
    DateTime? lastModified,
    List<Subtask> subtasks = const [],
    this.projectId,
    this.categoryId,
    List<String> tagIds = const [],
  }) : title = title.trim(),
       description = description.trim(),
       startDate = _dateOnly(startDate),
       dueDate = _dateOnly(dueDate),
       recurrenceSeriesId =
           recurrenceSeriesId ?? (recurrenceRule == null ? null : id),
       notes = _normalizeOptionalText(notes),
       tags = List.unmodifiable(_normalizeTags(tags)),
       tagIds = List.unmodifiable(_normalizeTags(tagIds)),
       reminders = List.unmodifiable(reminders),
       subtasks = List.unmodifiable(subtasks),
       isImportant = isImportant || isPinned,
       createdAt = createdAt ?? lastModified ?? DateTime.now(),
       lastModified = lastModified ?? DateTime.now() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Task ID cannot be empty.');
    }
    if (this.title.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Task title cannot be empty.');
    }
    ScheduleValidation.validate(
      startDate: this.startDate,
      dueDate: this.dueDate,
      startTime: startTime,
      dueTime: dueTime,
      endTime: endTime,
      estimatedDuration: estimatedDuration,
      isAllDay: isAllDay,
    );
    if (occurrenceIndex < 0) {
      throw ArgumentError.value(
        occurrenceIndex,
        'occurrenceIndex',
        'Occurrence index cannot be negative.',
      );
    }
    if (reminders.map((reminder) => reminder.id).toSet().length !=
        reminders.length) {
      throw ArgumentError('Reminder IDs must be unique within a task.');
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
  final Duration? dueTime;
  final Duration? endTime;
  final Duration? estimatedDuration;
  final bool isAllDay;
  final DateTime? actualCompletedAt;
  final RecurrenceRule? recurrenceRule;
  final String? recurrenceSeriesId;
  final int occurrenceIndex;
  final List<TaskReminder> reminders;
  final String? notes;
  final List<String> tags;
  final List<String> tagIds;
  final List<Subtask> subtasks;
  final String? projectId;
  final String? categoryId;
  final bool isImportant;
  final bool isFavourite;
  final bool isPinned;
  final bool isArchived;
  final EisenhowerQuadrant? matrixQuadrant;
  final DateTime createdAt;
  final DateTime lastModified;

  bool get completed => status == TodoStatus.completed;
  int get completedSubtaskCount =>
      subtasks.where((subtask) => subtask.completed).length;
  int get activeSubtaskCount => subtasks
      .where((subtask) => subtask.status != TodoStatus.cancelled)
      .length;
  double get progress =>
      activeSubtaskCount == 0 ? 0 : completedSubtaskCount / activeSubtaskCount;
  int get progressPercentage => (progress * 100).round();
  DateTime? get startAt =>
      startDate == null ? null : _combine(startDate!, startTime);
  DateTime? get dueAt => dueDate == null
      ? null
      : dueTime == null
      ? _endOfDay(dueDate!)
      : _combine(dueDate!, dueTime);

  Todo copyWith({
    String? title,
    String? description,
    TodoStatus? status,
    TodoPriority? priority,
    TodoCategory? category,
    DateTime? startDate,
    DateTime? dueDate,
    Duration? startTime,
    Duration? dueTime,
    Duration? endTime,
    Duration? estimatedDuration,
    bool? isAllDay,
    DateTime? actualCompletedAt,
    RecurrenceRule? recurrenceRule,
    String? recurrenceSeriesId,
    int? occurrenceIndex,
    List<TaskReminder>? reminders,
    String? notes,
    List<String>? tags,
    bool? isImportant,
    bool? isFavourite,
    bool? isPinned,
    bool? isArchived,
    EisenhowerQuadrant? matrixQuadrant,
    DateTime? createdAt,
    DateTime? lastModified,
    List<Subtask>? subtasks,
    String? projectId,
    String? categoryId,
    List<String>? tagIds,
    bool clearStartDate = false,
    bool clearDueDate = false,
    bool clearStartTime = false,
    bool clearDueTime = false,
    bool clearEndTime = false,
    bool clearEstimatedDuration = false,
    bool clearNotes = false,
    bool clearProject = false,
    bool clearCategory = false,
    bool clearActualCompletedAt = false,
    bool clearRecurrenceRule = false,
    bool clearRecurrenceSeriesId = false,
    bool clearMatrixQuadrant = false,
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
      dueTime: clearDueTime ? null : dueTime ?? this.dueTime,
      endTime: clearEndTime ? null : endTime ?? this.endTime,
      estimatedDuration: clearEstimatedDuration
          ? null
          : estimatedDuration ?? this.estimatedDuration,
      isAllDay: isAllDay ?? this.isAllDay,
      actualCompletedAt: clearActualCompletedAt
          ? null
          : actualCompletedAt ?? this.actualCompletedAt,
      recurrenceRule: clearRecurrenceRule
          ? null
          : recurrenceRule ?? this.recurrenceRule,
      recurrenceSeriesId: clearRecurrenceSeriesId
          ? null
          : recurrenceSeriesId ?? this.recurrenceSeriesId,
      occurrenceIndex: occurrenceIndex ?? this.occurrenceIndex,
      reminders: reminders ?? this.reminders,
      notes: clearNotes ? null : notes ?? this.notes,
      tags: tags ?? this.tags,
      tagIds: tagIds ?? this.tagIds,
      subtasks: subtasks ?? this.subtasks,
      projectId: clearProject ? null : projectId ?? this.projectId,
      categoryId: clearCategory ? null : categoryId ?? this.categoryId,
      isImportant: isImportant ?? this.isImportant,
      isFavourite: isFavourite ?? this.isFavourite,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      matrixQuadrant: clearMatrixQuadrant
          ? null
          : matrixQuadrant ?? this.matrixQuadrant,
      createdAt: createdAt ?? this.createdAt,
      lastModified: lastModified ?? this.lastModified,
    );
  }

  static String? _normalizeOptionalText(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  static DateTime? _dateOnly(DateTime? value) => value == null
      ? null
      : value.isUtc
      ? DateTime.utc(value.year, value.month, value.day)
      : DateTime(value.year, value.month, value.day);

  static DateTime _combine(DateTime date, Duration? time) {
    final hour = time?.inHours ?? 0;
    final minute = (time?.inMinutes ?? 0) % 60;
    final second = (time?.inSeconds ?? 0) % 60;
    final millisecond = (time?.inMilliseconds ?? 0) % 1000;
    final microsecond = (time?.inMicroseconds ?? 0) % 1000;
    if (date.isUtc) {
      return DateTime.utc(
        date.year,
        date.month,
        date.day,
        hour,
        minute,
        second,
        millisecond,
        microsecond,
      );
    }
    return DateTime(
      date.year,
      date.month,
      date.day,
      hour,
      minute,
      second,
      millisecond,
      microsecond,
    );
  }

  static DateTime _endOfDay(DateTime date) => date.isUtc
      ? DateTime.utc(date.year, date.month, date.day, 23, 59, 59, 999)
      : DateTime(date.year, date.month, date.day, 23, 59, 59, 999);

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
