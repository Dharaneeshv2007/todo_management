import '../models/todo.dart';
import '../models/todo_filter_option.dart';
import '../models/todo_sort_option.dart';

class TodoQueryService {
  const TodoQueryService();

  List<Todo> query({
    required Iterable<Todo> todos,
    String searchQuery = '',
    TodoFilterOption filter = TodoFilterOption.all,
    TodoSortOption sort = TodoSortOption.defaultOrder,
  }) {
    final normalizedQuery = searchQuery.trim().toLowerCase();
    final results = todos.where((todo) {
      final matchesSearch =
          normalizedQuery.isEmpty ||
          todo.title.toLowerCase().contains(normalizedQuery) ||
          todo.description.toLowerCase().contains(normalizedQuery) ||
          todo.category.label.toLowerCase().contains(normalizedQuery) ||
          todo.priority.label.toLowerCase().contains(normalizedQuery);

      final matchesFilter = switch (filter) {
        TodoFilterOption.all => true,
        TodoFilterOption.pending => !todo.completed,
        TodoFilterOption.completed => todo.completed,
        TodoFilterOption.highPriority ||
        TodoFilterOption.mediumPriority ||
        TodoFilterOption.lowPriority => todo.priority == filter.priority,
      };

      return matchesSearch && matchesFilter;
    }).toList();

    switch (sort) {
      case TodoSortOption.defaultOrder:
        break;
      case TodoSortOption.priorityHighToLow:
        results.sort((a, b) => b.priority.rank.compareTo(a.priority.rank));
      case TodoSortOption.priorityLowToHigh:
        results.sort((a, b) => a.priority.rank.compareTo(b.priority.rank));
      case TodoSortOption.dueDateEarliest:
        results.sort(_compareDueDates);
      case TodoSortOption.dueDateLatest:
        results.sort((a, b) => _compareDueDates(a, b, descending: true));
    }

    return results;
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
