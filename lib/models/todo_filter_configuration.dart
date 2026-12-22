import 'todo_filter_option.dart';
import 'todo_sort_option.dart';

class TodoFilterConfiguration {
  TodoFilterConfiguration({
    this.filter = TodoFilterOption.all,
    Set<TodoFilterOption> filters = const {},
    this.sort = TodoSortOption.defaultOrder,
    this.projectId,
    this.categoryId,
    this.tagId,
  }) : filters = Set.unmodifiable(filters);

  final TodoFilterOption filter;
  final Set<TodoFilterOption> filters;
  final TodoSortOption sort;
  final String? projectId;
  final String? categoryId;
  final String? tagId;
}

class SavedTodoFilter {
  const SavedTodoFilter({
    required this.id,
    required this.name,
    required this.configuration,
  });

  final String id;
  final String name;
  final TodoFilterConfiguration configuration;
}
