import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_mvp/main.dart';
import 'package:todo_mvp/models/recurrence_rule.dart';
import 'package:todo_mvp/models/subtask.dart';
import 'package:todo_mvp/models/todo.dart';
import 'package:todo_mvp/models/todo_category.dart';
import 'package:todo_mvp/models/todo_filter_option.dart';
import 'package:todo_mvp/models/todo_priority.dart';
import 'package:todo_mvp/models/todo_sort_option.dart';
import 'package:todo_mvp/models/todo_status.dart';
import 'package:todo_mvp/repositories/in_memory_todo_repository.dart';

Todo _task({
  required String id,
  required String title,
  TodoStatus status = TodoStatus.notStarted,
  DateTime? dueDate,
  RecurrenceRule? recurrenceRule,
}) => Todo(
  id: id,
  title: title,
  description: '',
  status: status,
  priority: TodoPriority.medium,
  category: TodoCategory.general,
  dueDate: dueDate,
  recurrenceRule: recurrenceRule,
  lastModified: DateTime(2026, 12, 16),
);

Future<void> _openHistory(WidgetTester tester) async {
  await tester.tap(find.byTooltip('More task tools'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Archive, trash, and activity'));
  await tester.pumpAndSettle();
}

Future<void> _selectTask(WidgetTester tester, String title) async {
  final card = find
      .ancestor(of: find.text(title), matching: find.byType(Card))
      .first;
  await tester.tap(find.descendant(of: card, matching: find.byType(Checkbox)));
  await tester.pumpAndSettle();
}

void _useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _openTaskActions(WidgetTester tester, String title) async {
  final card = find
      .ancestor(of: find.text(title), matching: find.byType(Card))
      .first;
  await tester.tap(
    find.descendant(of: card, matching: find.byTooltip('Task actions')),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('task CRUD works with search, filtering, sorting and restore', (
    tester,
  ) async {
    _useTallViewport(tester);
    final repository = InMemoryTodoRepository(
      initialTodos: [
        _task(id: 'zebra', title: 'Zebra audit task'),
        _task(id: 'apple', title: 'Apple audit task'),
      ],
    );
    await tester.pumpWidget(TodoApp(repository: repository));
    await tester.pumpAndSettle();

    final search = find.byType(TextField).first;
    await tester.enterText(search, 'audit');
    await tester.pumpAndSettle();
    expect(find.text('Zebra audit task'), findsOneWidget);
    expect(find.text('Apple audit task'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<TodoSortOption>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alphabetical').last);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Apple audit task')).dy,
      lessThan(tester.getTopLeft(find.text('Zebra audit task')).dy),
    );

    final appleCard = find
        .ancestor(
          of: find.text('Apple audit task'),
          matching: find.byType(Card),
        )
        .first;
    await tester.tap(
      find.descendant(of: appleCard, matching: find.byType(Checkbox)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<TodoFilterOption>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Completed').last);
    await tester.pumpAndSettle();
    expect(find.text('Apple audit task'), findsOneWidget);
    expect(find.text('Zebra audit task'), findsNothing);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<TodoFilterOption>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Zebra audit task'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'Updated audit task',
    );
    await tester.scrollUntilVisible(
      find.text('Save Changes'),
      450,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Updated audit task'), findsOneWidget);
    await tester.tap(find.byTooltip('Undo last task operation'));
    await tester.pumpAndSettle();
    expect(find.text('Zebra audit task'), findsOneWidget);
    await tester.tap(find.byTooltip('Redo task operation'));
    await tester.pumpAndSettle();
    expect(find.text('Updated audit task'), findsOneWidget);

    await _openTaskActions(tester, 'Updated audit task');
    await tester.tap(find.text('Delete task'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Recently deleted (1)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Updated audit task'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bulk completion and archive integrate with trash restore', (
    tester,
  ) async {
    _useTallViewport(tester);
    final repository = InMemoryTodoRepository(
      initialTodos: [
        _task(id: 'first', title: 'First bulk task'),
        _task(id: 'second', title: 'Second bulk task'),
      ],
    );
    await tester.pumpWidget(TodoApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Select tasks'));
    await tester.pumpAndSettle();
    await _selectTask(tester, 'First bulk task');
    await _selectTask(tester, 'Second bulk task');
    await tester.tap(find.byTooltip('Bulk task actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Complete selected'));
    await tester.pumpAndSettle();
    for (final title in ['First bulk task', 'Second bulk task']) {
      await tester.scrollUntilVisible(
        find.text(title),
        250,
        scrollable: find.byType(Scrollable).last,
      );
      final card = find
          .ancestor(of: find.text(title), matching: find.byType(Card))
          .first;
      expect(
        find.descendant(of: card, matching: find.text('Completed')),
        findsOneWidget,
      );
    }

    await _selectTask(tester, 'First bulk task');
    await _selectTask(tester, 'Second bulk task');
    await tester.tap(find.byTooltip('Bulk task actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive selected'));
    await tester.pumpAndSettle();
    expect(find.text('First bulk task'), findsNothing);

    await _openHistory(tester);
    expect(find.text('First bulk task'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Second bulk task'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Second bulk task'), findsOneWidget);
    await tester.tap(find.byTooltip('Archived task actions').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.text('First bulk task'), findsNothing);
    expect(find.text('Second bulk task'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await _openTaskActions(tester, 'First bulk task');
    await tester.tap(find.text('Delete task'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    await _openHistory(tester);
    await tester.tap(find.text('Trash'));
    await tester.pumpAndSettle();
    expect(find.text('First bulk task'), findsOneWidget);

    await tester.tap(find.byTooltip('Trashed task actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete permanently'));
    await tester.pumpAndSettle();
    expect(find.text('Delete permanently?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('First bulk task'), findsOneWidget);

    await tester.tap(find.byTooltip('Trashed task actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(find.text('Trash is empty.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('task editor configures reminders and recurring schedules', (
    tester,
  ) async {
    final recurring = _task(
      id: 'recurring',
      title: 'Recurring reminder task',
      dueDate: DateTime.now().add(const Duration(days: 2)),
      recurrenceRule: RecurrenceRule(
        frequency: RecurrenceFrequency.daily,
        repetitionCount: 1,
      ),
    );
    final repository = InMemoryTodoRepository(initialTodos: [recurring]);
    await tester.pumpWidget(TodoApp(repository: repository));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Recurring reminder task'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Add reminder'),
      450,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Every day'), findsOneWidget);
    await tester.tap(find.text('Add reminder'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '10');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Save Changes'),
      450,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();
    expect(find.text('Reminder'), findsOneWidget);

    final taskCard = find
        .ancestor(
          of: find.text('Recurring reminder task'),
          matching: find.byType(Card),
        )
        .first;
    await tester.tap(
      find.descendant(of: taskCard, matching: find.byType(Checkbox)),
    );
    await tester.pumpAndSettle();
    expect(await repository.getTodos(), hasLength(2));
    expect((await repository.getTodos()).last.reminders, hasLength(1));
    expect(tester.takeException(), isNull);
  });

  testWidgets('subtasks can be completed, edited and deleted in the editor', (
    tester,
  ) async {
    final parent = _task(id: 'parent', title: 'Checklist parent').copyWith(
      subtasks: [
        Subtask(
          id: 'subtask-1',
          title: 'Review checklist',
          description: 'Check the details',
        ),
      ],
    );
    await tester.pumpWidget(
      TodoApp(repository: InMemoryTodoRepository(initialTodos: [parent])),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Checklist parent'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Review checklist'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    final checklistRow = find
        .ancestor(
          of: find.text('Review checklist'),
          matching: find.byType(ListTile),
        )
        .first;
    await tester.tap(
      find.descendant(of: checklistRow, matching: find.byType(Checkbox)),
    );
    await tester.pumpAndSettle();
    expect(find.text('1/1 complete · 100%'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit subtask'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'Revised checklist item',
    );
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    expect(find.text('Revised checklist item'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete subtask'));
    await tester.pumpAndSettle();
    expect(
      find.text('No subtasks yet. Add one or apply a template.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('project, category and tag management is interactive', (
    tester,
  ) async {
    _useTallViewport(tester);
    await tester.pumpWidget(TodoApp(repository: InMemoryTodoRepository()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Manage projects, categories and tags'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create project'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Release project');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    expect(find.text('Release project'), findsOneWidget);

    await tester.tap(find.text('Categories'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New category'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Events');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Events'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Events'), findsOneWidget);

    await tester.tap(find.text('Tags'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New tag'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'release');
    await tester.tap(find.text('Save').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('release'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('release'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('productivity dashboard filters and Pomodoro controls work', (
    tester,
  ) async {
    _useTallViewport(tester);
    await tester.pumpWidget(TodoApp(repository: InMemoryTodoRepository()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More task tools'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Productivity and focus'));
    await tester.pumpAndSettle();

    expect(find.text('Productivity dashboard'), findsOneWidget);
    expect(find.text('Total tasks'), findsOneWidget);
    expect(find.text('Priority distribution · active tasks'), findsOneWidget);
    await tester.tap(find.text('Today').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('Today ·'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Start 25 min'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Start 25 min'));
    await tester.pump();
    expect(find.text('Pause'), findsOneWidget);
    await tester.tap(find.text('Pause'));
    await tester.pumpAndSettle();
    expect(find.text('Resume'), findsOneWidget);
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(find.text('Start 25 min'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
