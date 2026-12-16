import 'package:flutter/foundation.dart';

import '../models/todo.dart';
import '../models/todo_filter_option.dart';
import '../models/todo_input.dart';
import '../models/todo_sort_option.dart';
import '../repositories/todo_repository.dart';
import '../services/todo_query_service.dart';

class TodoController extends ChangeNotifier {
  factory TodoController({
    required TodoRepository repository,
    TodoQueryService queryService = const TodoQueryService(),
  }) {
    return TodoController._(repository, queryService);
  }

  TodoController._(this._repository, this._queryService);

  final TodoRepository _repository;
  final TodoQueryService _queryService;
  List<Todo> _todos = [];
  String _searchQuery = '';
  TodoFilterOption _filter = TodoFilterOption.all;
  TodoSortOption _sort = TodoSortOption.defaultOrder;
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _loadError;

  List<Todo> get todos => List<Todo>.unmodifiable(_todos);
  String get searchQuery => _searchQuery;
  TodoFilterOption get filter => _filter;
  TodoSortOption get sort => _sort;
  bool get isLoading => _isLoading;
  String? get loadError => _loadError;

  List<Todo> get visibleTodos => _queryService.query(
    todos: _todos,
    searchQuery: _searchQuery,
    filter: _filter,
    sort: _sort,
  );

  Future<void> load() async {
    if (_isLoading || _hasLoaded) {
      return;
    }
    _isLoading = true;
    _loadError = null;
    notifyListeners();
    try {
      _todos = await _repository.getTodos();
      _hasLoaded = true;
    } on TodoRepositoryException catch (error) {
      _loadError = error.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setSearchQuery(String value) {
    if (_searchQuery == value) {
      return;
    }
    _searchQuery = value;
    notifyListeners();
  }

  void setFilter(TodoFilterOption value) {
    if (_filter == value) {
      return;
    }
    _filter = value;
    notifyListeners();
  }

  void setSort(TodoSortOption value) {
    if (_sort == value) {
      return;
    }
    _sort = value;
    notifyListeners();
  }

  Future<Todo> addTodo(TodoInput input) async {
    final timestamp = DateTime.now().microsecondsSinceEpoch;
    var id = timestamp.toString();
    var suffix = 0;
    while (_todos.any((todo) => todo.id == id)) {
      id = '$timestamp-${++suffix}';
    }
    final todo = Todo(
      id: id,
      title: input.title,
      description: input.description,
      priority: input.priority,
      category: input.category,
      dueDate: input.dueDate,
    );
    await _repository.addTodo(todo);
    _todos = [..._todos, todo];
    notifyListeners();
    return todo;
  }

  Future<void> updateTodo(String id, TodoInput input) async {
    final index = _todos.indexWhere((todo) => todo.id == id);
    if (index == -1) {
      throw TodoNotFoundException(id);
    }
    final existingTodo = _todos[index];
    final updatedTodo = Todo(
      id: existingTodo.id,
      title: input.title,
      description: input.description,
      completed: existingTodo.completed,
      priority: input.priority,
      category: input.category,
      dueDate: input.dueDate,
    );
    await _repository.updateTodo(updatedTodo);
    _todos = [..._todos]..[index] = updatedTodo;
    notifyListeners();
  }

  Future<void> deleteTodo(String id) async {
    await _repository.deleteTodo(id);
    _todos = _todos.where((todo) => todo.id != id).toList();
    notifyListeners();
  }

  Future<void> setCompleted(String id, bool completed) async {
    final index = _todos.indexWhere((todo) => todo.id == id);
    if (index == -1) {
      throw TodoNotFoundException(id);
    }
    final updatedTodo = _todos[index].copyWith(completed: completed);
    await _repository.updateTodo(updatedTodo);
    _todos = [..._todos]..[index] = updatedTodo;
    notifyListeners();
  }
}
