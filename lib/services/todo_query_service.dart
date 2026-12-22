import '../models/todo.dart';
import '../models/todo_filter_option.dart';
import '../models/todo_sort_option.dart';
import '../models/todo_status.dart';
import 'scheduling_service.dart';

class TodoQueryService {
  const TodoQueryService();

  List<Todo> query({
    required Iterable<Todo> todos,
    String searchQuery = '',
    TodoFilterOption filter = TodoFilterOption.all,
    Set<TodoFilterOption> filters = const {},
    TodoSortOption sort = TodoSortOption.defaultOrder,
    DateTime? now,
    Map<String, String> categoryNames = const {},
    Map<String, String> projectNames = const {},
    Map<String, String> tagNames = const {},
    String? projectFilterId,
    String? categoryFilterId,
    String? tagFilterId,
  }) {
    final currentTime = now ?? DateTime.now();
    final today = DateTime(currentTime.year, currentTime.month, currentTime.day);
    final tomorrow = today.add(const Duration(days: 1));
    final nextWeek = today.add(const Duration(days: 8));
    final recentCutoff = currentTime.subtract(const Duration(days: 7));
    final normalizedQuery = searchQuery.trim().toLowerCase();
    final source = todos.toList();
    final originalOrder = <Todo, int>{
      for (var index = 0; index < source.length; index++) source[index]: index,
    };
    final activeFilters = <TodoFilterOption>{
      ...filters.where((value) => value != TodoFilterOption.all),
      if (filter != TodoFilterOption.all) filter,
    };
    final showArchived = activeFilters.contains(TodoFilterOption.archived);
    final results = source.where((todo) {
      final matchesSearch =
          normalizedQuery.isEmpty ||
          _contains(todo.title, normalizedQuery) ||
          _contains(todo.description, normalizedQuery) ||
          _contains(todo.category.label, normalizedQuery) ||
          _contains(categoryNames[todo.categoryId], normalizedQuery) ||
          _contains(projectNames[todo.projectId], normalizedQuery) ||
          _contains(todo.priority.label, normalizedQuery) ||
          _contains(todo.status.label, normalizedQuery) ||
          _contains(todo.notes, normalizedQuery) ||
          todo.tags.any((tag) => _contains(tag, normalizedQuery)) ||
          todo.tagIds.any(
            (id) => _contains(tagNames[id], normalizedQuery),
          ) ||
          _matchesDueDate(todo.dueDate, normalizedQuery);
      if (!matchesSearch ||
          (showArchived ? !todo.isArchived : todo.isArchived) ||
          (projectFilterId != null && todo.projectId != projectFilterId) ||
          (categoryFilterId != null &&
              (todo.categoryId ?? todo.category.name) != categoryFilterId) ||
          (tagFilterId != null &&
              !todo.tagIds.contains(tagFilterId) &&
              !(tagNames[tagFilterId] != null &&
                  todo.tags.any(
                    (name) =>
                        name.toLowerCase() ==
                        tagNames[tagFilterId]!.toLowerCase(),
                  )))) {
        return false;
      }

      return activeFilters.every((option) {
        switch (option) {
          case TodoFilterOption.all:
            return true;
          case TodoFilterOption.pending:
            return todo.status != TodoStatus.completed &&
                todo.status != TodoStatus.cancelled;
          case TodoFilterOption.completed:
            return todo.status == TodoStatus.completed;
          case TodoFilterOption.inProgress:
            return todo.status == TodoStatus.inProgress;
          case TodoFilterOption.onHold:
            return todo.status == TodoStatus.onHold;
          case TodoFilterOption.cancelled:
            return todo.status == TodoStatus.cancelled;
          case TodoFilterOption.highPriority ||
                TodoFilterOption.mediumPriority ||
                TodoFilterOption.lowPriority ||
                TodoFilterOption.criticalPriority:
            return todo.priority == option.priority;
          case TodoFilterOption.overdue:
            return const SchedulingService().isOverdue(todo, currentTime);
          case TodoFilterOption.dueToday:
            return _isActive(todo) &&
                todo.dueDate != null &&
                _dateOnly(todo.dueDate!) == today;
          case TodoFilterOption.tomorrow:
            return _isActive(todo) &&
                todo.dueDate != null &&
                _dateOnly(todo.dueDate!) == tomorrow;
          case TodoFilterOption.upcoming:
            return _isActive(todo) &&
                todo.dueDate != null &&
                !_dateOnly(todo.dueDate!).isBefore(tomorrow) &&
                _dateOnly(todo.dueDate!).isBefore(nextWeek);
          case TodoFilterOption.recentlyModified:
            return !todo.lastModified.isBefore(recentCutoff);
          case TodoFilterOption.important:
            return todo.isImportant;
          case TodoFilterOption.favourites:
            return todo.isFavourite;
          case TodoFilterOption.pinned:
            return todo.isPinned;
          case TodoFilterOption.archived:
            return todo.isArchived;
          case TodoFilterOption.myDay:
            return _isActive(todo) &&
                (_dateOnlyOrNull(todo.startDate) == today ||
                    _dateOnlyOrNull(todo.dueDate) == today);
          case TodoFilterOption.nextSevenDays:
            return _isActive(todo) &&
                todo.dueDate != null &&
                !_dateOnly(todo.dueDate!).isBefore(today) &&
                _dateOnly(todo.dueDate!).isBefore(today.add(
                  const Duration(days: 7),
                ));
          case TodoFilterOption.recentlyAdded:
            return !todo.createdAt.isBefore(recentCutoff);
          case TodoFilterOption.recentlyCompleted:
            return todo.status == TodoStatus.completed &&
                todo.actualCompletedAt != null &&
                !todo.actualCompletedAt!.isBefore(recentCutoff);
        }
      });
    }).toList();

    int stable(int comparison, Todo a, Todo b) =>
        comparison != 0 ? comparison : originalOrder[a]!.compareTo(originalOrder[b]!);
    results.sort((a, b) {
      final pinned = _comparePinnedFirst(a, b);
      if (pinned != 0) return pinned;
      switch (sort) {
        case TodoSortOption.defaultOrder:
          if (activeFilters.contains(TodoFilterOption.recentlyModified)) {
            return stable(b.lastModified.compareTo(a.lastModified), a, b);
          }
          return stable(0, a, b);
        case TodoSortOption.priorityHighToLow:
          return stable(b.priority.rank.compareTo(a.priority.rank), a, b);
        case TodoSortOption.priorityLowToHigh:
          return stable(a.priority.rank.compareTo(b.priority.rank), a, b);
        case TodoSortOption.dueDateEarliest:
          return stable(_compareDueDates(a, b), a, b);
        case TodoSortOption.dueDateLatest:
          return stable(_compareDueDates(a, b, descending: true), a, b);
        case TodoSortOption.recentlyCreated:
          return stable(b.createdAt.compareTo(a.createdAt), a, b);
        case TodoSortOption.recentlyUpdated:
          return stable(b.lastModified.compareTo(a.lastModified), a, b);
        case TodoSortOption.alphabetical:
          return stable(
            a.title.toLowerCase().compareTo(b.title.toLowerCase()),
            a,
            b,
          );
        case TodoSortOption.estimatedDuration:
          return stable(_compareDurations(a, b), a, b);
        case TodoSortOption.completionStatus:
          return stable(a.completed == b.completed ? 0 : a.completed ? 1 : -1, a, b);
      }
    });
    return results;
  }

  static bool _contains(String? value, String query) =>
      value?.toLowerCase().contains(query) ?? false;

  static bool _isActive(Todo todo) =>
      todo.status != TodoStatus.completed &&
      todo.status != TodoStatus.cancelled;

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static DateTime? _dateOnlyOrNull(DateTime? value) =>
      value == null ? null : _dateOnly(value);

  static bool _matchesDueDate(DateTime? date, String query) {
    if (date == null) return false;
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    final candidates = [
      '$year-$month-$day',
      '$month/$day/$year',
      '$day/$month/$year',
      '${date.month}/$day/$year',
      '${date.day}/${date.month}/$year',
    ];
    return candidates.any((value) => value.contains(query));
  }

  int _comparePinnedFirst(Todo a, Todo b) {
    if (a.isPinned == b.isPinned) return 0;
    return a.isPinned ? -1 : 1;
  }

  int _compareDueDates(Todo a, Todo b, {bool descending = false}) {
    if (a.dueDate == null && b.dueDate == null) return 0;
    if (a.dueDate == null) return 1;
    if (b.dueDate == null) return -1;
    final comparison = a.dueDate!.compareTo(b.dueDate!);
    return descending ? -comparison : comparison;
  }

  int _compareDurations(Todo a, Todo b) {
    if (a.estimatedDuration == null && b.estimatedDuration == null) return 0;
    if (a.estimatedDuration == null) return 1;
    if (b.estimatedDuration == null) return -1;
    return a.estimatedDuration!.compareTo(b.estimatedDuration!);
  }
}
