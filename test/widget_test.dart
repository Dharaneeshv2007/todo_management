import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_mvp/controllers/todo_controller.dart';
import 'package:todo_mvp/main.dart';
import 'package:todo_mvp/models/todo.dart';
import 'package:todo_mvp/models/todo_category.dart';
import 'package:todo_mvp/models/todo_filter_option.dart';
import 'package:todo_mvp/models/todo_input.dart';
import 'package:todo_mvp/models/todo_priority.dart';
import 'package:todo_mvp/models/todo_sort_option.dart';
import 'package:todo_mvp/models/todo_status.dart';
import 'package:todo_mvp/models/subtask_input.dart';
import 'package:todo_mvp/repositories/in_memory_todo_repository.dart';
import 'package:todo_mvp/repositories/todo_repository.dart';
import 'package:todo_mvp/services/todo_query_service.dart';

void main() {
  group('Todo model', () {
    test('normalizes text and rejects an empty title', () {
      final todo = Todo(
        id: 'todo-1',
        title: '  Read a book  ',
        description: '  Before bed  ',
        priority: TodoPriority.high,
        category: TodoCategory.personal,
      );

      expect(todo.title, 'Read a book');
      expect(todo.description, 'Before bed');
      expect(
        () => TodoInput(title: '  ', description: ''),
        throwsArgumentError,
      );
    });

    test('rejects invalid date, time, duration, and empty task IDs', () {
      expect(
        () => TodoInput(
          title: 'Invalid dates',
          description: '',
          startDate: DateTime(2026, 12, 20),
          dueDate: DateTime(2026, 12, 19),
        ),
        throwsArgumentError,
      );
      expect(
        () => TodoInput(
          title: 'Invalid times',
          description: '',
          startTime: const Duration(hours: 11),
          endTime: const Duration(hours: 10),
        ),
        throwsArgumentError,
      );
      expect(
        () => TodoInput(
          title: 'Invalid duration',
          description: '',
          estimatedDuration: Duration.zero,
        ),
        throwsArgumentError,
      );
      expect(
        () => Todo(
          id: ' ',
          title: 'Task',
          description: '',
          priority: TodoPriority.low,
          category: TodoCategory.general,
        ),
        throwsArgumentError,
      );
    });

    test('normalizes and deduplicates tags and optional notes', () {
      final task = Todo(
        id: 'tags',
        title: 'Task',
        description: '',
        priority: TodoPriority.critical,
        category: TodoCategory.work,
        notes: '  Remember this  ',
        tags: [' focus ', '', 'focus', 'urgent'],
      );

      expect(task.notes, 'Remember this');
      expect(task.tags, ['focus', 'urgent']);
    });
  });

  group('TodoController', () {
    test('supports in-memory create, edit, complete, and delete', () async {
      final repository = InMemoryTodoRepository();
      final controller = TodoController(repository: repository);
      await controller.load();

      final todo = await controller.addTodo(
        TodoInput(title: 'Write tests', description: 'Controller coverage'),
      );
      expect(controller.todos, hasLength(1));

      await controller.updateTodo(
        todo.id,
        TodoInput(
          title: 'Write good tests',
          description: 'Controller coverage',
          priority: TodoPriority.high,
          dueDate: DateTime(2026, 12, 20),
        ),
      );
      expect(controller.todos.single.title, 'Write good tests');
      expect(controller.todos.single.dueDate, DateTime(2026, 12, 20));

      await controller.updateTodo(
        todo.id,
        TodoInput(title: 'Write good tests', description: ''),
      );
      expect(controller.todos.single.dueDate, isNull);

      await controller.setCompleted(todo.id, true);
      expect(controller.todos.single.completed, isTrue);

      await controller.deleteTodo(todo.id);
      expect(controller.todos, isEmpty);
      expect(controller.deletedTodos.single.id, todo.id);
      expect((await controller.undoDeletion())?.id, todo.id);
      expect(controller.todos, hasLength(1));
      expect(controller.deletedTodos, isEmpty);
      controller.dispose();
    });

    test(
      'supports detailed creation, duplication, quick actions and restore',
      () async {
        final now = DateTime(2026, 12, 16, 12);
        final controller = TodoController(
          repository: InMemoryTodoRepository(),
          clock: () => now,
        );
        await controller.load();
        final task = await controller.addTodo(
          TodoInput(
            title: '  Prepare release  ',
            description: 'Final checks',
            status: TodoStatus.inProgress,
            priority: TodoPriority.critical,
            category: TodoCategory.work,
            startDate: DateTime(2026, 12, 16),
            dueDate: DateTime(2026, 12, 20),
            startTime: const Duration(hours: 9),
            endTime: const Duration(hours: 10),
            estimatedDuration: const Duration(hours: 1),
            notes: 'Check the changelog',
            tags: ['release', 'qa'],
            isImportant: true,
            isFavourite: true,
            isPinned: true,
          ),
        );

        expect(task.title, 'Prepare release');
        expect(task.priority, TodoPriority.critical);
        expect(task.startTime, const Duration(hours: 9));
        expect(task.estimatedDuration, const Duration(hours: 1));
        expect(task.tags, ['release', 'qa']);

        final duplicate = await controller.duplicateTask(task.id);
        expect(duplicate.id, isNot(task.id));
        expect(duplicate.status, TodoStatus.notStarted);
        expect(duplicate.isPinned, isFalse);
        expect(duplicate.tags, task.tags);

        await controller.changePriority(duplicate.id, TodoPriority.high);
        await controller.setImportant(duplicate.id, true);
        await controller.setFavourite(duplicate.id, true);
        await controller.setPinned(duplicate.id, true);
        await controller.setImportant(duplicate.id, false);
        expect(controller.todos.last.priority, TodoPriority.high);
        expect(controller.todos.last.isImportant, isFalse);
        expect(controller.todos.last.isFavourite, isTrue);
        expect(controller.todos.last.isPinned, isFalse);

        await controller.addNote(duplicate.id, 'Follow up');
        expect(controller.todos.last.notes, 'Check the changelog\nFollow up');
        await controller.addNote(duplicate.id, 'Second note');
        expect(
          controller.todos.last.notes,
          'Check the changelog\nFollow up\nSecond note',
        );

        await controller.quickReschedule(duplicate.id, DateTime(2026, 12, 22));
        expect(controller.todos.last.dueDate, DateTime(2026, 12, 22));
        await controller.quickReschedule(duplicate.id, null);
        expect(controller.todos.last.dueDate, isNull);

        await controller.deleteTodo(task.id);
        expect(controller.deletedTodos.single.id, task.id);
        await controller.restoreDeletedTask(task.id);
        expect(controller.todos.any((todo) => todo.id == task.id), isTrue);
        await controller.deleteTodo(task.id);
        expect((await controller.undoDeletion())?.id, task.id);

        final quickTask = await controller.createQuickTask('Call the team');
        expect(quickTask.status, TodoStatus.notStarted);
        expect(quickTask.priority, TodoPriority.medium);
        controller.dispose();
      },
    );

    test('enforces status transitions and scheduling validation', () async {
      final controller = TodoController(
        repository: InMemoryTodoRepository(),
        clock: () => DateTime(2026, 12, 16),
      );
      await controller.load();
      final task = await controller.addTodo(
        TodoInput(
          title: 'Transition task',
          description: '',
          startDate: DateTime(2026, 12, 16),
        ),
      );

      await controller.changeStatus(task.id, TodoStatus.inProgress);
      await controller.changeStatus(task.id, TodoStatus.onHold);
      await controller.changeStatus(task.id, TodoStatus.completed);
      await expectLater(
        controller.changeStatus(task.id, TodoStatus.cancelled),
        throwsA(isA<InvalidTodoTransitionException>()),
      );
      await controller.changeStatus(task.id, TodoStatus.notStarted);
      await controller.changeStatus(task.id, TodoStatus.cancelled);

      await expectLater(
        controller.quickReschedule(task.id, DateTime(2026, 12, 15)),
        throwsArgumentError,
      );
      await expectLater(
        controller.addNote(task.id, '   '),
        throwsArgumentError,
      );
      controller.dispose();
    });

    test('edits all task fields and clears optional schedule fields', () async {
      final controller = TodoController(
        repository: InMemoryTodoRepository(),
        clock: () => DateTime(2026, 12, 16, 12),
      );
      await controller.load();
      final task = await controller.createQuickTask('First title');
      await controller.updateTodo(
        task.id,
        TodoInput(
          title: 'Revised title',
          description: 'Detailed text',
          status: TodoStatus.inProgress,
          priority: TodoPriority.critical,
          category: TodoCategory.college,
          startDate: DateTime(2026, 12, 16, 13),
          dueDate: DateTime(2026, 12, 18, 19),
          startTime: const Duration(hours: 8, minutes: 30),
          endTime: const Duration(hours: 9, minutes: 45),
          estimatedDuration: const Duration(minutes: 75),
          notes: 'First note',
          tags: ['exam', 'revision'],
          isImportant: true,
          isFavourite: true,
          isPinned: true,
        ),
      );
      final edited = controller.todos.single;
      expect(edited.title, 'Revised title');
      expect(edited.description, 'Detailed text');
      expect(edited.status, TodoStatus.inProgress);
      expect(edited.priority, TodoPriority.critical);
      expect(edited.category, TodoCategory.college);
      expect(edited.startDate, DateTime(2026, 12, 16));
      expect(edited.dueDate, DateTime(2026, 12, 18));
      expect(edited.startTime, const Duration(hours: 8, minutes: 30));
      expect(edited.endTime, const Duration(hours: 9, minutes: 45));
      expect(edited.estimatedDuration, const Duration(minutes: 75));
      expect(edited.notes, 'First note');
      expect(edited.tags, ['exam', 'revision']);
      expect(edited.isImportant, isTrue);
      expect(edited.isFavourite, isTrue);
      expect(edited.isPinned, isTrue);

      await controller.updateTodo(
        task.id,
        TodoInput(
          title: 'Revised title',
          description: 'No schedule',
          status: TodoStatus.completed,
          priority: TodoPriority.low,
          category: TodoCategory.personal,
        ),
      );
      final cleared = controller.todos.single;
      expect(cleared.status, TodoStatus.completed);
      expect(cleared.startDate, isNull);
      expect(cleared.dueDate, isNull);
      expect(cleared.startTime, isNull);
      expect(cleared.endTime, isNull);
      expect(cleared.estimatedDuration, isNull);
      expect(cleared.notes, isNull);
      expect(cleared.tags, isEmpty);
      controller.dispose();
    });

    test('rejects duplicate IDs in in-memory repository', () async {
      final task = Todo(
        id: 'duplicate',
        title: 'Task',
        description: '',
        priority: TodoPriority.medium,
        category: TodoCategory.general,
      );
      expect(
        () => InMemoryTodoRepository(initialTodos: [task, task]),
        throwsA(isA<TodoRepositoryException>()),
      );
      final repository = InMemoryTodoRepository(initialTodos: [task]);
      await expectLater(
        repository.addTodo(task),
        throwsA(isA<TodoRepositoryException>()),
      );
    });

    test('provides overdue, today, upcoming, and recent task views', () async {
      final now = DateTime(2026, 12, 16, 12);
      Todo task(
        String id, {
        DateTime? dueDate,
        DateTime? modified,
        TodoStatus status = TodoStatus.notStarted,
      }) => Todo(
        id: id,
        title: id,
        description: '',
        status: status,
        priority: TodoPriority.low,
        category: TodoCategory.general,
        dueDate: dueDate,
        lastModified: modified ?? now,
      );
      final controller = TodoController(
        repository: InMemoryTodoRepository(
          initialTodos: [
            task('overdue', dueDate: DateTime(2026, 12, 15)),
            task('today', dueDate: DateTime(2026, 12, 16)),
            task('upcoming', dueDate: DateTime(2026, 12, 23)),
            task(
              'old',
              dueDate: DateTime(2026, 12, 16),
              modified: DateTime(2026, 12, 1),
            ),
            task(
              'cancelled',
              dueDate: DateTime(2026, 12, 15),
              status: TodoStatus.cancelled,
            ),
          ],
        ),
        clock: () => now,
      );
      await controller.load();

      expect(controller.overdueTodos.map((todo) => todo.id), ['overdue']);
      expect(controller.dueTodayTodos.map((todo) => todo.id), ['today', 'old']);
      expect(controller.upcomingTodos.map((todo) => todo.id), ['upcoming']);
      expect(
        controller.recentlyModifiedTodos.map((todo) => todo.id),
        containsAll(['overdue', 'today', 'upcoming', 'cancelled']),
      );
      controller.dispose();
    });

    test('searches, filters, and sorts with typed options', () async {
      final controller = TodoController(
        repository: InMemoryTodoRepository(
          initialTodos: [
            Todo(
              id: 'later',
              title: 'Submit report',
              description: 'Work task',
              priority: TodoPriority.low,
              category: TodoCategory.work,
              dueDate: DateTime(2026, 12, 22),
            ),
            Todo(
              id: 'sooner',
              title: 'Review notes',
              description: 'College task',
              priority: TodoPriority.high,
              category: TodoCategory.college,
              dueDate: DateTime(2026, 12, 18),
            ),
            Todo(
              id: 'done',
              title: 'Archive notes',
              description: '',
              status: TodoStatus.completed,
              priority: TodoPriority.medium,
              category: TodoCategory.personal,
            ),
          ],
        ),
      );
      await controller.load();

      controller.setFilter(TodoFilterOption.pending);
      controller.setSort(TodoSortOption.dueDateEarliest);
      expect(controller.visibleTodos.map((todo) => todo.id), [
        'sooner',
        'later',
      ]);

      controller.setSearchQuery('college');
      expect(controller.visibleTodos.map((todo) => todo.id), ['sooner']);

      controller.setFilter(TodoFilterOption.completed);
      expect(controller.visibleTodos, isEmpty);

      controller.setFilter(TodoFilterOption.all);
      controller.setSearchQuery('');
      controller.setSort(TodoSortOption.priorityHighToLow);
      expect(controller.visibleTodos.map((todo) => todo.priority), [
        TodoPriority.high,
        TodoPriority.medium,
        TodoPriority.low,
      ]);
      controller.dispose();
    });
  });

  group('Subtask management', () {
    late TodoController controller;
    late Todo parent;

    setUp(() async {
      controller = TodoController(
        repository: InMemoryTodoRepository(),
        clock: () => DateTime(2026, 12, 16, 12),
      );
      await controller.load();
      parent = await controller.addTodo(
        TodoInput(title: 'Prepare release', description: ''),
      );
    });

    tearDown(() {
      controller.dispose();
    });

    test('creates, edits, completes, reorders, and deletes subtasks', () async {
      final first = await controller.addSubtask(
        parent.id,
        SubtaskInput(title: '  Write notes ', description: ' Draft '),
      );
      final second = await controller.addSubtask(
        parent.id,
        SubtaskInput(
          title: 'Run checks',
          description: '',
          priority: TodoPriority.high,
          dueDate: DateTime(2026, 12, 20, 10),
        ),
      );
      expect(first.id, isNot(second.id));
      expect(controller.todos.single.subtasks, [first, second]);

      await controller.updateSubtask(
        parent.id,
        first.id,
        SubtaskInput(
          title: 'Write release notes',
          description: 'Include highlights',
          priority: TodoPriority.critical,
          dueDate: DateTime(2026, 12, 21),
        ),
      );
      final edited = controller.todos.single.subtasks.first;
      expect(edited.id, first.id);
      expect(edited.title, 'Write release notes');
      expect(edited.description, 'Include highlights');
      expect(edited.priority, TodoPriority.critical);
      expect(edited.dueDate, DateTime(2026, 12, 21));

      await controller.setSubtaskCompleted(parent.id, first.id, true);
      expect(controller.todos.single.subtasks.first.completed, isTrue);
      expect(controller.todos.single.progress, 0.5);
      expect(controller.todos.single.progressPercentage, 50);
      expect(controller.todos.single.completed, isFalse);

      await controller.setSubtaskCompleted(parent.id, second.id, true);
      expect(controller.todos.single.progressPercentage, 100);
      expect(controller.todos.single.completed, isFalse);
      await controller.setSubtaskCompleted(parent.id, first.id, false);
      expect(
        controller.todos.single.subtasks.first.status,
        TodoStatus.notStarted,
      );
      expect(controller.todos.single.progressPercentage, 50);

      await controller.reorderSubtasks(parent.id, 0, 1);
      expect(controller.todos.single.subtasks.map((subtask) => subtask.id), [
        second.id,
        first.id,
      ]);
      await controller.deleteSubtask(parent.id, first.id);
      expect(controller.todos.single.subtasks.map((subtask) => subtask.id), [
        second.id,
      ]);
      expect(controller.todos, hasLength(1));
    });

    test(
      'parent edits preserve checklist and duplicate creates fresh items',
      () async {
        final subtask = await controller.addSubtask(
          parent.id,
          SubtaskInput(title: 'Review changes', description: ''),
        );
        await controller.setSubtaskCompleted(parent.id, subtask.id, true);

        await controller.updateTodo(
          parent.id,
          TodoInput(title: 'Updated parent', description: 'Keep checklist'),
        );
        expect(controller.todos.single.subtasks.single.id, subtask.id);
        expect(controller.todos.single.subtasks.single.completed, isTrue);

        final duplicate = await controller.duplicateTask(parent.id);
        expect(duplicate.subtasks, hasLength(1));
        expect(duplicate.subtasks.single.id, isNot(subtask.id));
        expect(duplicate.subtasks.single.completed, isFalse);
        expect(duplicate.completed, isFalse);
      },
    );

    test(
      'checklist templates can be saved and applied with fresh IDs',
      () async {
        final original = await controller.addSubtask(
          parent.id,
          SubtaskInput(
            title: 'Check deployment',
            description: 'Verify health',
            priority: TodoPriority.high,
          ),
        );
        await controller.setSubtaskCompleted(parent.id, original.id, true);
        final template = await controller.saveChecklistTemplate(
          parent.id,
          'Release checklist',
        );
        final otherParent = await controller.addTodo(
          TodoInput(title: 'Deploy update', description: ''),
        );

        await controller.applyChecklistTemplate(otherParent.id, template.id);
        final applied = controller.todos.last.subtasks.single;
        expect(applied.id, isNot(original.id));
        expect(applied.title, original.title);
        expect(applied.description, original.description);
        expect(applied.priority, original.priority);
        expect(applied.completed, isFalse);

        controller.deleteChecklistTemplate(template.id);
        expect(controller.checklistTemplates, isEmpty);
      },
    );

    test('tasks without subtasks have zero progress', () {
      expect(parent.progress, 0);
      expect(parent.progressPercentage, 0);
      expect(parent.completedSubtaskCount, 0);
    });
  });

  group('Project, category and tag management', () {
    late TodoController controller;
    late DateTime now;

    setUp(() async {
      now = DateTime(2026, 12, 16, 12);
      controller = TodoController(
        repository: InMemoryTodoRepository(),
        clock: () => now,
      );
      await controller.load();
    });

    tearDown(() {
      controller.dispose();
    });

    test(
      'projects support metadata, counts, progress, archive and safe delete',
      () async {
        final project = await controller.createProject(
          name: 'Release',
          description: 'Ship the update',
          colorValue: 0xFF005DBA,
          iconCodePoint: 0xe8b8,
          deadline: DateTime(2026, 12, 30, 12),
        );
        final first = await controller.addTodo(
          TodoInput(
            title: 'Review changes',
            description: '',
            projectId: project.id,
          ),
        );
        final second = await controller.addTodo(
          TodoInput(
            title: 'Publish release',
            description: '',
            projectId: project.id,
          ),
        );
        await controller.setCompleted(first.id, true);

        expect(project.taskCount(controller.todos), 2);
        expect(project.completedTaskCount(controller.todos), 1);
        expect(project.pendingTaskCount(controller.todos), 1);
        expect(project.progress(controller.todos), 0.5);

        controller.setProjectFilter(project.id);
        expect(controller.visibleTodos, hasLength(2));
        controller.setSearchQuery('release');
        expect(controller.visibleTodos, hasLength(2));
        controller.setSearchQuery('');

        controller.updateProject(
          project.id,
          project.copyWith(name: 'Product release'),
        );
        expect(controller.projects.single.name, 'Product release');
        controller.archiveProject(project.id, true);
        expect(controller.activeProjects, isEmpty);
        expect(controller.projectFilterId, isNull);
        controller.archiveProject(project.id, false);

        await controller.deleteTodo(second.id);
        await controller.deleteProject(project.id);
        expect(controller.projects, isEmpty);
        expect(controller.todos.map((todo) => todo.id), [first.id]);
        expect(controller.todos.single.projectId, isNull);
        expect(controller.deletedTodos.single.projectId, isNull);
      },
    );

    test(
      'categories include defaults and protect categories with tasks',
      () async {
        expect(
          controller.categories
              .where((category) => category.isBuiltIn)
              .map((category) => category.name),
          containsAll([
            'Personal',
            'Work',
            'College',
            'Health',
            'Shopping',
            'General',
          ]),
        );
        final category = controller.createCategory(
          name: 'Volunteering',
          colorValue: 0xFF386A20,
          iconCodePoint: 0xe80c,
        );
        final task = await controller.addTodo(
          TodoInput(
            title: 'Help at event',
            description: '',
            categoryId: category.id,
          ),
        );
        expect(controller.tasksForCategory(category.id), [task]);
        expect(
          () => controller.deleteCategory(category.id),
          throwsA(isA<TodoRepositoryException>()),
        );
        await controller.deleteTodo(task.id);
        expect(
          () => controller.deleteCategory(category.id),
          throwsA(isA<TodoRepositoryException>()),
        );
        await controller.restoreDeletedTask(task.id);
        expect(
          () => controller.deleteCategory('general'),
          throwsA(isA<TodoRepositoryException>()),
        );

        controller.updateCategory(
          category.id,
          category.copyWith(name: 'Community'),
        );
        controller.setCategoryFilter(category.id);
        controller.setSearchQuery('community');
        expect(controller.visibleTodos.single.id, task.id);
        controller.setSearchQuery('');
        controller.setCategoryFilter(null);

        await controller.updateTodo(
          task.id,
          TodoInput(
            title: task.title,
            description: task.description,
            category: TodoCategory.work,
            categoryId: TodoCategory.work.name,
          ),
        );
        expect(controller.tasksForCategory(category.id), isEmpty);
        controller.deleteCategory(category.id);
        expect(
          controller.categories.any((item) => item.id == category.id),
          isFalse,
        );
      },
    );

    test(
      'tags support assignment, search, filtering, counts and removal',
      () async {
        final releaseTag = controller.createTag('release');
        final reviewTag = controller.createTag('review');
        final task = await controller.addTodo(
          TodoInput(
            title: 'Prepare notes',
            description: '',
            tagIds: [releaseTag.id, reviewTag.id],
          ),
        );
        expect(task.tags, ['release', 'review']);
        expect(controller.taskCountForTag(releaseTag.id), 1);

        controller.setTagFilter(reviewTag.id);
        expect(controller.visibleTodos.single.id, task.id);
        controller.setTagFilter(null);
        controller.setSearchQuery('release');
        expect(controller.visibleTodos.single.id, task.id);
        controller.setSearchQuery('');

        await controller.updateTag(releaseTag.id, 'shipping');
        expect(controller.todos.single.tags, ['shipping', 'review']);
        controller.setSearchQuery('shipping');
        expect(controller.visibleTodos.single.id, task.id);
        controller.setSearchQuery('');

        await controller.removeTagFromTask(task.id, reviewTag.id);
        expect(controller.todos.single.tags, ['shipping']);
        await controller.deleteTag(releaseTag.id);
        expect(controller.todos.single.tags, isEmpty);
        expect(controller.todos.single.tagIds, isEmpty);
      },
    );

    test(
      'metadata names are unique and tag assignment validates IDs',
      () async {
        await controller.createProject(name: 'Planning');
        expect(
          () => controller.createProject(name: ' planning '),
          throwsArgumentError,
        );
        controller.createCategory(
          name: 'Events',
          colorValue: 0xFF005DBA,
          iconCodePoint: 0xe8b8,
        );
        expect(
          () => controller.createCategory(
            name: 'EVENTS',
            colorValue: 0xFF005DBA,
            iconCodePoint: 0xe8b8,
          ),
          throwsArgumentError,
        );
        expect(() => controller.createTag('   '), throwsArgumentError);
        final task = await controller.createQuickTask('Write agenda');
        await expectLater(
          controller.assignTags(task.id, ['missing-tag']),
          throwsA(isA<TodoNotFoundException>()),
        );
      },
    );
  });

  test('query service leaves undated tasks last in either date order', () {
    final todos = [
      Todo(
        id: 'undated',
        title: 'Undated',
        description: '',
        priority: TodoPriority.low,
        category: TodoCategory.general,
      ),
      Todo(
        id: 'dated',
        title: 'Dated',
        description: '',
        priority: TodoPriority.low,
        category: TodoCategory.general,
        dueDate: DateTime(2026, 12, 16),
      ),
    ];
    const queryService = TodoQueryService();

    expect(
      queryService
          .query(todos: todos, sort: TodoSortOption.dueDateEarliest)
          .map((todo) => todo.id),
      ['dated', 'undated'],
    );
    expect(
      queryService
          .query(todos: todos, sort: TodoSortOption.dueDateLatest)
          .map((todo) => todo.id),
      ['dated', 'undated'],
    );
  });

  test('pinned tasks stay at the top while sorting', () {
    final tasks = [
      Todo(
        id: 'later',
        title: 'Later',
        description: '',
        priority: TodoPriority.critical,
        category: TodoCategory.general,
        dueDate: DateTime(2026, 12, 20),
      ),
      Todo(
        id: 'pinned',
        title: 'Pinned',
        description: '',
        priority: TodoPriority.low,
        category: TodoCategory.general,
        dueDate: DateTime(2026, 12, 22),
        isPinned: true,
      ),
    ];

    expect(
      const TodoQueryService()
          .query(todos: tasks, sort: TodoSortOption.priorityHighToLow)
          .map((todo) => todo.id),
      ['pinned', 'later'],
    );
  });

  testWidgets('user can validate, add, and complete a todo', (tester) async {
    await tester.pumpWidget(const TodoApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Take a walk');
    await tester.scrollUntilVisible(
      find.text('Save Todo'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save Todo'));
    await tester.pumpAndSettle();
    expect(find.text('Take a walk'), findsOneWidget);

    await tester.ensureVisible(find.byType(Checkbox));
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });

  testWidgets('user can add a checklist while editing a task', (tester) async {
    await tester.pumpWidget(const TodoApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Release task');
    await tester.scrollUntilVisible(
      find.text('Save Todo'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save Todo'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Release task'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byTooltip('Add subtask'),
      500,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byTooltip('Add subtask'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Review deployment');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Review deployment'), findsOneWidget);
  });

  testWidgets('user can open project, category and tag management', (
    tester,
  ) async {
    await tester.pumpWidget(const TodoApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Manage projects, categories and tags'));
    await tester.pumpAndSettle();
    expect(find.text('Manage tasks'), findsOneWidget);
    expect(find.text('Projects'), findsOneWidget);

    await tester.tap(find.text('Categories'));
    await tester.pumpAndSettle();
    expect(find.text('Health'), findsOneWidget);
    expect(find.text('Shopping'), findsOneWidget);

    await tester.tap(find.text('Tags'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New tag'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'focus');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('focus'), findsOneWidget);
  });
}
