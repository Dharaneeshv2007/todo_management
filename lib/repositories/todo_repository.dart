import '../models/todo.dart';

abstract interface class TodoRepository {
  Future<List<Todo>> getTodos();

  Future<void> addTodo(Todo todo);

  Future<void> updateTodo(Todo todo);

  Future<void> deleteTodo(String id);
}

class TodoRepositoryException implements Exception {
  const TodoRepositoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class TodoNotFoundException extends TodoRepositoryException {
  const TodoNotFoundException(String id) : super('Todo "$id" was not found.');
}

class InvalidTodoTransitionException extends TodoRepositoryException {
  const InvalidTodoTransitionException(String from, String to)
    : super('Cannot change task status from "$from" to "$to".');
}
