import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:todo_mvp/controllers/productivity_controller.dart';
import 'package:todo_mvp/controllers/todo_controller.dart';
import 'package:todo_mvp/repositories/in_memory_todo_repository.dart';
import 'package:todo_mvp/screens/productivity_screen.dart';
import 'package:todo_mvp/services/productivity_service.dart';

void main() {
  testWidgets('productivity screen renders analytics with no tasks', (
    tester,
  ) async {
    final todos = TodoController(repository: InMemoryTodoRepository());
    await todos.load();
    final productivity = ProductivityController(
      service: ProductivityService(startTicker: false),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: ProductivityScreen(
          todoController: todos,
          productivityController: productivity,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Productivity dashboard'), findsOneWidget);
    expect(find.text('Total tasks'), findsOneWidget);
    expect(find.text('Weekly productivity · this week'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    productivity.dispose();
    todos.dispose();
  });
}
