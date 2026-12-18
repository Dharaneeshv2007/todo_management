import '../models/todo.dart';
import '../models/todo_filter_option.dart';
import '../models/todo_sort_option.dart';
import '../models/todo_status.dart';

class TodoQueryService {
  const TodoQueryService();

  List<Todo> query({
    required Iterable<Todo> todos,
    String searchQuery = '',
    TodoFilterOption filter = TodoFilterOption.all,
    TodoSortOption sort = TodoSortOption.defaultOrder,
    DateTime? now,
    Map<String, String> categoryNames = const {},
    Map<String, String> projectNames = const {},
  }) {
    final currentTime = now ?? DateTime.now();
    final today = DateTime(
      currentTime.year,
      currentTime.month,
      currentTime.day,
    );
    final tomorrow = today.add(const Duration(days: 1));
    final nextWeek = today.add(const Duration(days: 8));
    final recentCutoff = currentTime.subtract(const Duration(days: 7));
    final normalizedQuery = searchQuery.trim().toLowerCase();
    final source = todos.toList();
    final originalOrder = <Todo, int>{
      for (var index = 0; index < source.length; index++) source[index]: index,
    };
    final results = source.where((todo) {
      final matchesSearch =
          normalizedQuery.isEmpty ||
          todo.title.toLowerCase().contains(normalizedQuery) ||
          todo.description.toLowerCase().contains(normalizedQuery) ||
          todo.category.label.toLowerCase().contains(normalizedQuery) ||
          (categoryNames[todo.categoryId]?.toLowerCase().contains(
                normalizedQuery,
              ) ??
              false) ||
          (projectNames[todo.projectId]?.toLowerCase().contains(
                normalizedQuery,
              ) ??
              false) ||
          todo.priority.label.toLowerCase().contains(normalizedQuery) ||
          (todo.notes?.toLowerCase().contains(normalizedQuery) ?? false) ||
          todo.tags.any((tag) => tag.toLowerCase().contains(normalizedQuery));

      final matchesFilter = switch (filter) {
        TodoFilterOption.all => true,
        TodoFilterOption.pending =>
          todo.status != TodoStatus.completed &&
              todo.status != TodoStatus.cancelled,
        TodoFilterOption.completed => todo.status == TodoStatus.completed,
        TodoFilterOption.inProgress => todo.status == TodoStatus.inProgress,
        TodoFilterOption.onHold => todo.status == TodoStatus.onHold,
        TodoFilterOption.cancelled => todo.status == TodoStatus.cancelled,
        TodoFilterOption.highPriority ||
        TodoFilterOption.mediumPriority ||
        TodoFilterOption.lowPriority ||
        TodoFilterOption.criticalPriority => todo.priority == filter.priority,
        TodoFilterOption.overdue =>
          todo.dueDate != null &&
              _dateOnly(todo.dueDate!).isBefore(today) &&
              todo.status != TodoStatus.completed &&
              todo.status != TodoStatus.cancelled,
        TodoFilterOption.dueToday =>
          todo.dueDate != null &&
              _dateOnly(todo.dueDate!) == today &&
              todo.status != TodoStatus.completed &&
              todo.status != TodoStatus.cancelled,
        TodoFilterOption.upcoming =>
          todo.dueDate != null &&
              !_dateOnly(todo.dueDate!).isBefore(tomorrow) &&
              _dateOnly(todo.dueDate!).isBefore(nextWeek) &&
              todo.status != TodoStatus.completed &&
              todo.status != TodoStatus.cancelled,
        TodoFilterOption.recentlyModified => !todo.lastModified.isBefore(
          recentCutoff,
        ),
        TodoFilterOption.important => todo.isImportant,
        TodoFilterOption.favourites => todo.isFavourite,
      };

      return matchesSearch && matchesFilter;
    }).toList();

    switch (sort) {
      case TodoSortOption.defaultOrder:
        results.sort((a, b) {
          final pinned = _comparePinnedFirst(a, b);
          if (pinned != 0) {
            return pinned;
          }
          if (filter == TodoFilterOption.recentlyModified) {
            final modified = b.lastModified.compareTo(a.lastModified);
            if (modified != 0) {
              return modified;
            }
          }
          return originalOrder[a]!.compareTo(originalOrder[b]!);
        });
      case TodoSortOption.priorityHighToLow:
        results.sort((a, b) {
          final pinned = _comparePinnedFirst(a, b);
          if (pinned != 0) {
            return pinned;
          }
          final priority = b.priority.rank.compareTo(a.priority.rank);
          return priority != 0
              ? priority
              : originalOrder[a]!.compareTo(originalOrder[b]!);
        });
      case TodoSortOption.priorityLowToHigh:
        results.sort((a, b) {
          final pinned = _comparePinnedFirst(a, b);
          if (pinned != 0) {
            return pinned;
          }
          final priority = a.priority.rank.compareTo(b.priority.rank);
          return priority != 0
              ? priority
              : originalOrder[a]!.compareTo(originalOrder[b]!);
        });
      case TodoSortOption.dueDateEarliest:
        results.sort((a, b) {
          final pinned = _comparePinnedFirst(a, b);
          if (pinned != 0) {
            return pinned;
          }
          final dueDate = _compareDueDates(a, b);
          return dueDate != 0
              ? dueDate
              : originalOrder[a]!.compareTo(originalOrder[b]!);
        });
      case TodoSortOption.dueDateLatest:
        results.sort((a, b) {
          final pinned = _comparePinnedFirst(a, b);
          if (pinned != 0) {
            return pinned;
          }
          final dueDate = _compareDueDates(a, b, descending: true);
          return dueDate != 0
              ? dueDate
              : originalOrder[a]!.compareTo(originalOrder[b]!);
        });
    }

    return results;
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  int _comparePinnedFirst(Todo a, Todo b) {
    if (a.isPinned == b.isPinned) {
      return 0;
    }
    return a.isPinned ? -1 : 1;
  }

  int _compareDueDates(Todo a, Todo b, {bool descending = false}) {
    if (a.dueDate == null && b.dueDate == null) {
      return 0;
    }
    if (a.dueDate == null) {
      return 1;
    }
    if (b.dueDate == null) {
      return -1;
    }
    final comparison = a.dueDate!.compareTo(b.dueDate!);
    return descending ? -comparison : comparison;
  }
}
