import 'package:flutter_test/flutter_test.dart';
import 'package:todo_mvp/controllers/todo_controller.dart';
import 'package:todo_mvp/models/task_activity_event.dart';
import 'package:todo_mvp/models/recurrence_rule.dart';
import 'package:todo_mvp/models/subtask.dart';
import 'package:todo_mvp/models/todo.dart';
import 'package:todo_mvp/models/todo_category.dart';
import 'package:todo_mvp/models/todo_input.dart';
import 'package:todo_mvp/models/todo_priority.dart';
import 'package:todo_mvp/models/todo_status.dart';
import 'package:todo_mvp/repositories/in_memory_todo_repository.dart';
import 'package:todo_mvp/repositories/todo_repository.dart';

class _FailOnceRepository extends InMemoryTodoRepository {
  String? failUpdateId;

  @override
  Future<void> updateTodo(Todo todo) async {
    if (todo.id == failUpdateId) {
      failUpdateId = null;
      throw const TodoRepositoryException('Simulated update failure.');
    }
    await super.updateTodo(todo);
  }
}

void main() {
  late TodoController controller;

  setUp(() async {
    controller = TodoController(
      repository: InMemoryTodoRepository(),
      clock: () => DateTime(2026, 12, 23, 10),
    );
    await controller.load();
  });

  tearDown(() => controller.dispose());

  Future<String> addTask(String title) async {
    final task = await controller.addTodo(
      TodoInput(
        title: title,
        description: 'Description',
        category: TodoCategory.general,
      ),
    );
    return task.id;
  }

  test('undo and redo creation, edits, and completion changes', () async {
    final id = await addTask('Undoable task');
    expect(controller.canUndo, isTrue);

    await controller.undo();
    expect(controller.todos, isEmpty);
    expect(controller.canRedo, isTrue);
    await controller.redo();
    expect(controller.todos.single.id, id);

    await controller.updateTodo(
      id,
      TodoInput(
        title: 'Edited task',
        description: 'Updated description',
        category: TodoCategory.general,
      ),
    );
    expect(controller.todos.single.title, 'Edited task');
    await controller.undo();
    expect(controller.todos.single.title, 'Undoable task');
    await controller.redo();
    expect(controller.todos.single.title, 'Edited task');

    await controller.changePriority(id, TodoPriority.high);
    expect(controller.todos.single.priority, TodoPriority.high);
    await controller.undo();
    expect(controller.todos.single.priority, TodoPriority.medium);
    await controller.redo();
    expect(controller.todos.single.priority, TodoPriority.high);

    await controller.quickReschedule(id, DateTime(2026, 12, 30));
    expect(
      controller.activityHistory.any(
        (event) => event.type == TaskActivityType.dueDateChanged,
      ),
      isTrue,
    );
    await controller.undo();
    expect(controller.todos.single.dueDate, isNull);

    await controller.setCompleted(id, true);
    expect(controller.todos.single.status, TodoStatus.completed);
    await controller.undo();
    expect(controller.todos.single.status, TodoStatus.notStarted);
    await controller.redo();
    expect(controller.todos.single.status, TodoStatus.completed);
    expect(
      controller.activityHistory.any(
        (event) => event.type == TaskActivityType.completed,
      ),
      isTrue,
    );
  });

  test('completed task creation records its real completion time', () async {
    final task = await controller.addTodo(
      TodoInput(
        title: 'Already completed',
        description: '',
        status: TodoStatus.completed,
      ),
    );

    expect(task.actualCompletedAt, DateTime(2026, 12, 23, 10));
    expect(
      controller.activityHistory.map((event) => event.type),
      contains(TaskActivityType.completed),
    );
  });

  test(
    'editing legacy completed tasks does not invent completion dates',
    () async {
      final legacy = Todo(
        id: 'legacy-completed',
        title: 'Legacy completed',
        description: '',
        status: TodoStatus.completed,
        priority: TodoPriority.medium,
        category: TodoCategory.general,
        actualCompletedAt: null,
        lastModified: DateTime(2020, 1, 1),
      );
      final legacyController = TodoController(
        repository: InMemoryTodoRepository(initialTodos: [legacy]),
        clock: () => DateTime(2026, 12, 23, 10),
      );
      await legacyController.load();

      await legacyController.updateTodo(
        legacy.id,
        TodoInput(
          title: 'Legacy task edited',
          description: '',
          status: TodoStatus.completed,
        ),
      );

      expect(legacyController.todos.single.actualCompletedAt, isNull);
      legacyController.dispose();
    },
  );

  test('subtask progress ignores cancelled items', () {
    final task = Todo(
      id: 'checklist-progress',
      title: 'Checklist progress',
      description: '',
      priority: TodoPriority.medium,
      category: TodoCategory.general,
      subtasks: [
        Subtask(
          id: 'done',
          title: 'Done',
          description: '',
          status: TodoStatus.completed,
        ),
        Subtask(
          id: 'cancelled',
          title: 'Cancelled',
          description: '',
          status: TodoStatus.cancelled,
        ),
      ],
    );

    expect(task.activeSubtaskCount, 1);
    expect(task.completedSubtaskCount, 1);
    expect(task.progress, 1);
  });

  test('trash supports restore, undo/redo, and permanent deletion', () async {
    final id = await addTask('Trash task');
    await controller.deleteTodo(id);
    expect(controller.todos, isEmpty);
    expect(controller.deletedTodos.single.id, id);
    expect(controller.deletedAt(id), isNotNull);

    await controller.undo();
    expect(controller.todos.single.id, id);
    expect(controller.deletedTodos, isEmpty);
    await controller.redo();
    expect(controller.deletedTodos.single.id, id);

    await controller.restoreDeletedTask(id);
    expect(controller.todos.single.id, id);
    expect(controller.deletedAt(id), isNull);
    await controller.deleteTodo(id);
    await controller.permanentlyDeleteTask(id);
    expect(controller.deletedTodos, isEmpty);
    expect(controller.canUndo, isFalse);

    final archivedId = await addTask('Permanent archive task');
    await controller.setArchived(archivedId, true);
    await controller.permanentlyDeleteTask(archivedId);
    expect(controller.todos.any((task) => task.id == archivedId), isFalse);
  });

  test('empty trash permanently removes all trashed tasks', () async {
    await addTask('First deleted task');
    await addTask('Second deleted task');
    for (final task in List.of(controller.todos)) {
      await controller.deleteTodo(task.id);
    }

    await controller.emptyTrash();
    expect(controller.deletedTodos, isEmpty);
    expect(controller.canUndo, isFalse);
  });

  test('undo deletion targets the task from its undo action', () async {
    final firstId = await addTask('First task');
    final secondId = await addTask('Second task');
    await controller.deleteTodo(firstId);
    await controller.deleteTodo(secondId);

    await controller.undoDeletion(id: firstId);
    expect(controller.todos.map((task) => task.id), [firstId]);
    expect(controller.deletedTodos.map((task) => task.id), [secondId]);
  });

  test(
    'undoing recurring completion also removes its generated occurrence',
    () async {
      final task = await controller.addTodo(
        TodoInput(
          title: 'Recurring task',
          description: '',
          category: TodoCategory.general,
          dueDate: DateTime(2026, 12, 23),
          recurrenceRule: RecurrenceRule(
            frequency: RecurrenceFrequency.daily,
            repetitionCount: 2,
          ),
        ),
      );
      await controller.setCompleted(task.id, true);
      expect(controller.todos, hasLength(2));

      await controller.undo();
      expect(controller.todos, hasLength(1));
      expect(controller.todos.single.status, TodoStatus.notStarted);

      await controller.redo();
      expect(controller.todos, hasLength(2));
      expect(controller.todos.first.status, TodoStatus.completed);
    },
  );

  test('archives pending and completed tasks and can restore them', () async {
    final pendingId = await addTask('Pending archive');
    final completedId = await addTask('Completed archive');
    await controller.setCompleted(completedId, true);

    await controller.setArchived(pendingId, true);
    await controller.setArchived(completedId, true);
    expect(controller.archivedTodos.map((task) => task.id).toSet(), {
      pendingId,
      completedId,
    });

    await controller.restoreArchivedTask(pendingId);
    expect(controller.archivedTodos.map((task) => task.id), [completedId]);
    expect(
      controller.activityHistory
          .where((event) => event.type == TaskActivityType.archived)
          .length,
      2,
    );
  });

  test('bulk changes group into an undoable operation', () async {
    final firstId = await addTask('First task');
    final secondId = await addTask('Second task');
    final project = await controller.createProject(name: 'Project');
    final category = controller.createCategory(
      name: 'Research',
      colorValue: 0xFF112233,
      iconCodePoint: 0xe8b8,
    );
    controller.createTag('important');

    await controller.bulkChangePriority([
      firstId,
      secondId,
    ], TodoPriority.critical);
    expect(controller.todos.map((task) => task.priority), [
      TodoPriority.critical,
      TodoPriority.critical,
    ]);
    await controller.undo();
    expect(controller.todos.map((task) => task.priority), [
      TodoPriority.medium,
      TodoPriority.medium,
    ]);
    await controller.redo();

    await controller.bulkChangeCategory([firstId, secondId], category.id);
    await controller.bulkAssignProject([firstId, secondId], project.id);
    await controller.bulkAddTags([firstId, secondId], ['important']);
    expect(
      controller.todos.every((task) => task.projectId == project.id),
      isTrue,
    );
    expect(
      controller.todos.every((task) => task.categoryId == category.id),
      isTrue,
    );
    expect(
      controller.todos.every((task) => task.tags.contains('important')),
      isTrue,
    );

    await controller.bulkComplete([firstId, secondId]);
    expect(controller.todos.every((task) => task.completed), isTrue);
    await controller.undo();
    expect(controller.todos.every((task) => !task.completed), isTrue);

    await controller.bulkArchive([firstId, secondId]);
    expect(controller.archivedTodos, hasLength(2));
    await controller.bulkDelete([firstId, secondId]);
    expect(controller.deletedTodos, hasLength(2));
    await controller.undo();
    expect(controller.todos, hasLength(2));
    expect(controller.archivedTodos, hasLength(2));
  });

  test('failed bulk operations restore state and notify listeners', () async {
    final repository = _FailOnceRepository();
    final failingController = TodoController(repository: repository);
    await failingController.load();
    final first = await failingController.createQuickTask('First');
    final second = await failingController.createQuickTask('Second');
    final observedPriorities = <List<TodoPriority>>[];
    failingController.addListener(
      () => observedPriorities.add(
        failingController.todos.map((todo) => todo.priority).toList(),
      ),
    );
    repository.failUpdateId = second.id;

    await expectLater(
      failingController.bulkChangePriority([
        first.id,
        second.id,
      ], TodoPriority.critical),
      throwsA(isA<TodoRepositoryException>()),
    );

    expect(
      failingController.todos.map((todo) => todo.priority),
      everyElement(TodoPriority.medium),
    );
    expect(
      observedPriorities.last,
      everyElement(TodoPriority.medium),
      reason: 'The rollback state must be published to listening widgets.',
    );
    failingController.dispose();
  });

  test(
    'failed bulk tag changes roll back newly-created tag metadata',
    () async {
      final repository = _FailOnceRepository();
      final failingController = TodoController(repository: repository);
      await failingController.load();
      final task = await failingController.createQuickTask('Tag target');
      repository.failUpdateId = task.id;

      await expectLater(
        failingController.bulkAddTags([task.id], ['temporary']),
        throwsA(isA<TodoRepositoryException>()),
      );

      expect(failingController.tags, isEmpty);
      expect(failingController.todos.single.tags, isEmpty);
      failingController.dispose();
    },
  );

  test(
    'failed project deletion preserves persisted task assignments',
    () async {
      final repository = _FailOnceRepository();
      final failingController = TodoController(repository: repository);
      await failingController.load();
      final project = await failingController.createProject(name: 'Project');
      final first = await failingController.addTodo(
        TodoInput(
          title: 'First project task',
          description: '',
          projectId: project.id,
        ),
      );
      final second = await failingController.addTodo(
        TodoInput(
          title: 'Second project task',
          description: '',
          projectId: project.id,
        ),
      );
      repository.failUpdateId = second.id;

      await expectLater(
        failingController.deleteProject(project.id),
        throwsA(isA<TodoRepositoryException>()),
      );

      expect(failingController.projects.single.id, project.id);
      expect(
        failingController.todos.map((task) => task.projectId),
        everyElement(project.id),
      );
      final persisted = await repository.getTodos();
      expect(persisted.map((task) => task.projectId), everyElement(project.id));
      expect(
        persisted.map((task) => task.id),
        containsAll([first.id, second.id]),
      );
      failingController.dispose();
    },
  );

  test('rejected bulk tag assignment does not create orphan tags', () async {
    await expectLater(
      controller.bulkAddTags(['missing-task'], ['orphan-tag']),
      throwsA(isA<TodoNotFoundException>()),
    );
    expect(controller.tags, isEmpty);
  });

  test(
    'invalid task metadata does not leave a newly-created orphan tag',
    () async {
      await expectLater(
        controller.addTodo(
          TodoInput(
            title: 'Invalid category',
            description: '',
            categoryId: 'missing-category',
            tags: ['orphan-tag'],
          ),
        ),
        throwsA(isA<TodoNotFoundException>()),
      );
      expect(controller.tags, isEmpty);
    },
  );

  test('duplication can omit subtasks, reminders, and recurrence', () async {
    final original = await controller.addTodo(
      TodoInput(
        title: 'Original',
        description: '',
        category: TodoCategory.general,
      ),
    );
    final copy = await controller.duplicateTask(
      original.id,
      includeSubtasks: false,
      copyReminders: false,
      copyRecurrence: false,
    );
    expect(copy.subtasks, isEmpty);
    expect(copy.reminders, isEmpty);
    expect(copy.recurrenceRule, isNull);
    expect(copy.id, isNot(original.id));
  });
}
