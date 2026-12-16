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
import 'package:todo_mvp/repositories/in_memory_todo_repository.dart';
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
              completed: true,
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

  testWidgets('user can validate, add, and complete a todo', (tester) async {
    await tester.pumpWidget(const TodoApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Todo'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a title'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Take a walk');
    await tester.tap(find.text('Save Todo'));
    await tester.pumpAndSettle();
    expect(find.text('Take a walk'), findsOneWidget);

    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isTrue);
  });
}
