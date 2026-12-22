import 'package:flutter_test/flutter_test.dart';
import 'package:todo_mvp/controllers/todo_controller.dart';
import 'package:todo_mvp/models/eisenhower_quadrant.dart';
import 'package:todo_mvp/models/todo.dart';
import 'package:todo_mvp/models/todo_category.dart';
import 'package:todo_mvp/models/todo_filter_option.dart';
import 'package:todo_mvp/models/todo_priority.dart';
import 'package:todo_mvp/models/todo_sort_option.dart';
import 'package:todo_mvp/models/todo_status.dart';
import 'package:todo_mvp/repositories/in_memory_todo_repository.dart';
import 'package:todo_mvp/services/todo_query_service.dart';

Todo _task({
  required String id,
  String title = 'Task',
  String description = '',
  TodoStatus status = TodoStatus.notStarted,
  TodoPriority priority = TodoPriority.medium,
  DateTime? dueDate,
  DateTime? createdAt,
  DateTime? lastModified,
  Duration? estimatedDuration,
  List<String> tags = const [],
  List<String> tagIds = const [],
  String? projectId,
  String? categoryId,
  bool important = false,
  bool favourite = false,
  bool archived = false,
}) {
  return Todo(
    id: id,
    title: title,
    description: description,
    status: status,
    priority: priority,
    category: TodoCategory.work,
    dueDate: dueDate,
    createdAt: createdAt ?? DateTime(2026, 12, 1),
    lastModified: lastModified ?? DateTime(2026, 12, 1),
    estimatedDuration: estimatedDuration,
    tags: tags,
    tagIds: tagIds,
    projectId: projectId,
    categoryId: categoryId,
    isImportant: important,
    isFavourite: favourite,
    isArchived: archived,
  );
}

void main() {
  const service = TodoQueryService();
  final now = DateTime(2026, 12, 22, 12);

  test('combines multiple filters, search and metadata dimensions', () {
    final matching = _task(
      id: 'matching',
      title: 'Release notes',
      description: 'Prepare the release',
      status: TodoStatus.inProgress,
      priority: TodoPriority.critical,
      dueDate: DateTime(2026, 12, 23),
      tags: ['Launch'],
      tagIds: ['launch-id'],
      projectId: 'project',
      categoryId: 'work-category',
      important: true,
      favourite: true,
    );
    final wrongStatus = _task(
      id: 'wrong-status',
      title: 'Release checklist',
      status: TodoStatus.notStarted,
      priority: TodoPriority.critical,
      favourite: true,
    );
    final wrongPriority = _task(
      id: 'wrong-priority',
      title: 'Release memo',
      status: TodoStatus.inProgress,
      priority: TodoPriority.high,
      favourite: true,
    );

    final results = service.query(
      todos: [matching, wrongStatus, wrongPriority],
      searchQuery: 'rElEaSe',
      filters: {
        TodoFilterOption.inProgress,
        TodoFilterOption.criticalPriority,
        TodoFilterOption.favourites,
        TodoFilterOption.tomorrow,
      },
      now: now,
      projectNames: const {'project': 'Roadmap'},
      categoryNames: const {'work-category': 'Engineering'},
    );

    expect(results.map((todo) => todo.id), ['matching']);
    expect(
      service
          .query(
            todos: [matching],
            searchQuery: 'roadmap',
            projectNames: const {'project': 'Roadmap'},
            now: now,
          )
          .map((todo) => todo.id),
      ['matching'],
    );
    for (final searchableValue in [
      'prepare the release',
      'engineering',
      'in progress',
      'critical',
      'Launch Tag',
    ]) {
      expect(
        service
            .query(
              todos: [matching],
              searchQuery: searchableValue,
              now: now,
              categoryNames: const {'work-category': 'Engineering'},
              tagNames: const {'launch-id': 'Launch Tag'},
            )
            .map((todo) => todo.id),
        ['matching'],
        reason: 'Expected "$searchableValue" to match a task field.',
      );
    }
    expect(
      service
          .query(todos: [matching], searchQuery: 'launch', now: now)
          .map((todo) => todo.id),
      ['matching'],
    );
    expect(
      service
          .query(todos: [matching], searchQuery: '2026-12-23', now: now)
          .map((todo) => todo.id),
      ['matching'],
    );
  });

  test('supports each requested sort dimension with stable null handling', () {
    final older = _task(
      id: 'older',
      title: 'Zulu',
      createdAt: DateTime(2026, 12, 1),
      lastModified: DateTime(2026, 12, 5),
      estimatedDuration: const Duration(minutes: 60),
    );
    final newer = _task(
      id: 'newer',
      title: 'Alpha',
      createdAt: DateTime(2026, 12, 3),
      lastModified: DateTime(2026, 12, 8),
      estimatedDuration: const Duration(minutes: 20),
      status: TodoStatus.completed,
    );
    final tasks = [older, newer];

    List<String> sorted(TodoSortOption sort) => service
        .query(todos: tasks, sort: sort, now: now)
        .map((todo) => todo.id)
        .toList();

    expect(sorted(TodoSortOption.recentlyCreated), ['newer', 'older']);
    expect(sorted(TodoSortOption.recentlyUpdated), ['newer', 'older']);
    expect(sorted(TodoSortOption.alphabetical), ['newer', 'older']);
    expect(sorted(TodoSortOption.estimatedDuration), ['newer', 'older']);
    expect(sorted(TodoSortOption.completionStatus), ['older', 'newer']);
  });

  test('saved filter configurations can be reused and removed', () async {
    final controller = TodoController(
      repository: InMemoryTodoRepository(),
      clock: () => now,
    );
    await controller.load();
    controller.setFilter(TodoFilterOption.pending);
    controller.setAdvancedFilters({
      TodoFilterOption.highPriority,
      TodoFilterOption.important,
    });
    controller.setSort(TodoSortOption.alphabetical);
    final saved = controller.saveCurrentFilter('Work focus');

    controller.clearAllFilters();
    controller.setSort(TodoSortOption.defaultOrder);
    controller.applySavedFilter(saved.id);

    expect(controller.filter, TodoFilterOption.pending);
    expect(controller.advancedFilters, {
      TodoFilterOption.highPriority,
      TodoFilterOption.important,
    });
    expect(controller.sort, TodoSortOption.alphabetical);

    controller.setSearchQuery('release');
    controller.recordSearch();
    controller.setSearchQuery('RELEASE');
    controller.recordSearch();
    expect(controller.recentSearches, ['RELEASE']);
    controller.clearSearchHistory();
    expect(controller.recentSearches, isEmpty);

    controller.deleteSavedFilter(saved.id);
    expect(controller.savedFilters, isEmpty);
    controller.dispose();
  });

  test('archived tasks are isolated to the Archived filter', () {
    final active = _task(id: 'active');
    final archived = _task(id: 'archived', archived: true);

    expect(service.query(todos: [active, archived]), [active]);
    expect(
      service.query(
        todos: [active, archived],
        filter: TodoFilterOption.archived,
      ),
      [archived],
    );
  });

  test('tasks can be manually assigned to a matrix quadrant', () async {
    final task = _task(id: 'matrix-task');
    final controller = TodoController(
      repository: InMemoryTodoRepository(initialTodos: [task]),
      clock: () => now,
    );
    await controller.load();
    await controller.assignMatrixQuadrant(
      task.id,
      EisenhowerQuadrant.importantNotUrgent,
    );

    expect(
      controller.todos.single.matrixQuadrant,
      EisenhowerQuadrant.importantNotUrgent,
    );
    await controller.setArchived(task.id, true);
    expect(controller.todos.single.isArchived, isTrue);
    expect(
      controller.todos.single.matrixQuadrant,
      EisenhowerQuadrant.importantNotUrgent,
    );
    controller.dispose();
  });
}
