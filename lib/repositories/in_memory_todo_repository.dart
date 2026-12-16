import '../models/todo.dart';
import 'todo_repository.dart';

class InMemoryTodoRepository implements TodoRepository {
  InMemoryTodoRepository({List<Todo> initialTodos = const []})
    : _todos = List<Todo>.of(initialTodos) {
    final ids = _todos.map((todo) => todo.id).toSet();
    if (ids.length != _todos.length) {
      throw const TodoRepositoryException('Task IDs must be unique.');
    }
  }

  final List<Todo> _todos;

  @override
  Future<List<Todo>> getTodos() async => List<Todo>.unmodifiable(_todos);

  @override
  Future<void> addTodo(Todo todo) async {
    if (_todos.any((existing) => existing.id == todo.id)) {
      throw TodoRepositoryException(
        'A todo with ID "${todo.id}" already exists.',
      );
    }
    _todos.add(todo);
  }

  @override
  Future<void> updateTodo(Todo todo) async {
    final index = _todos.indexWhere((existing) => existing.id == todo.id);
    if (index == -1) {
      throw TodoNotFoundException(todo.id);
    }
    _todos[index] = todo;
  }

  @override
  Future<void> deleteTodo(String id) async {
    final index = _todos.indexWhere((todo) => todo.id == id);
    if (index == -1) {
      throw TodoNotFoundException(id);
    }
    _todos.removeAt(index);
  }
}
