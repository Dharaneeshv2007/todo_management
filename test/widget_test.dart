import 'package:flutter_test/flutter_test.dart';
import 'package:todo_mvp/models/todo.dart';

void main() {
  test('Todo model can be created', () {
    final todo = Todo(
      id: '1',
      title: 'Test Todo',
      description: 'Testing Todo model',
      priority: 'High',
      category: 'College',
    );

    expect(todo.title, 'Test Todo');
    expect(todo.description, 'Testing Todo model');
    expect(todo.priority, 'High');
    expect(todo.category, 'College');
    expect(todo.completed, false);
  });

  test('Todo can be converted to map and back', () {
    final todo = Todo(
      id: '1',
      title: 'Test Todo',
      description: 'Testing storage',
      priority: 'High',
      category: 'College',
    );

    final map = todo.toMap();
    final restoredTodo = Todo.fromMap(map);

    expect(restoredTodo.id, todo.id);
    expect(restoredTodo.title, todo.title);
    expect(restoredTodo.description, todo.description);
    expect(restoredTodo.priority, todo.priority);
    expect(restoredTodo.category, todo.category);
    expect(restoredTodo.completed, todo.completed);
  });
}