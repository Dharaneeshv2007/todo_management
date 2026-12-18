import 'package:flutter/foundation.dart';

import '../models/todo.dart';
import '../models/todo_category.dart';
import '../models/checklist_template.dart';
import '../models/todo_filter_option.dart';
import '../models/todo_input.dart';
import '../models/todo_priority.dart';
import '../models/todo_sort_option.dart';
import '../models/todo_status.dart';
import '../models/subtask.dart';
import '../models/subtask_input.dart';
import '../repositories/todo_repository.dart';
import '../services/todo_query_service.dart';

class TodoController extends ChangeNotifier {
  factory TodoController({
    required TodoRepository repository,
    TodoQueryService queryService = const TodoQueryService(),
    DateTime Function()? clock,
  }) {
    return TodoController._(repository, queryService, clock ?? DateTime.now);
  }

  TodoController._(this._repository, this._queryService, this._clock);

  final TodoRepository _repository;
  final TodoQueryService _queryService;
  final DateTime Function() _clock;
  List<Todo> _todos = [];
  final List<Todo> _deletedTodos = [];
  final List<ChecklistTemplate> _checklistTemplates = [];
  String _searchQuery = '';
  TodoFilterOption _filter = TodoFilterOption.all;
  TodoSortOption _sort = TodoSortOption.defaultOrder;
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _loadError;
  int _subtaskIdSequence = 0;

  List<Todo> get todos => List<Todo>.unmodifiable(_todos);
  List<Todo> get deletedTodos => List<Todo>.unmodifiable(_deletedTodos);
  List<ChecklistTemplate> get checklistTemplates =>
      List<ChecklistTemplate>.unmodifiable(_checklistTemplates);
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
    now: _clock(),
  );

  List<Todo> get overdueTodos => _query(TodoFilterOption.overdue);
  List<Todo> get dueTodayTodos => _query(TodoFilterOption.dueToday);
  List<Todo> get upcomingTodos => _query(TodoFilterOption.upcoming);
  List<Todo> get recentlyModifiedTodos =>
      _query(TodoFilterOption.recentlyModified);

  List<Todo> _query(TodoFilterOption filter) =>
      _queryService.query(todos: _todos, filter: filter, now: _clock());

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
    final task = _createTodo(input);
    await _repository.addTodo(task);
    _todos = [..._todos, task];
    notifyListeners();
    return task;
  }

  Future<Todo> createQuickTask(String title) => addTodo(
    TodoInput(
      title: title,
      description: '',
      priority: TodoPriority.medium,
      category: TodoCategory.general,
    ),
  );

  Future<Todo> duplicateTask(String id) async {
    final original = _findTodo(id);
    final duplicate =
        _createTodo(
          TodoInput.fromTodo(
            original,
          ).copyWith(status: TodoStatus.notStarted, isPinned: false),
        ).copyWith(
          subtasks: original.subtasks
              .map(
                (subtask) => Subtask(
                  id: _newSubtaskId(),
                  title: subtask.title,
                  description: subtask.description,
                  priority: subtask.priority,
                  dueDate: subtask.dueDate,
                ),
              )
              .toList(),
        );
    await _repository.addTodo(duplicate);
    _todos = [..._todos, duplicate];
    notifyListeners();
    return duplicate;
  }

  Future<void> updateTodo(String id, TodoInput input) async {
    final index = _todos.indexWhere((todo) => todo.id == id);
    if (index == -1) {
      throw TodoNotFoundException(id);
    }
    final existingTodo = _todos[index];
    _validateTransition(existingTodo.status, input.status);
    final updatedTodo = _fromInput(
      id,
      input,
      lastModified: _clock(),
    ).copyWith(subtasks: existingTodo.subtasks);
    await _repository.updateTodo(updatedTodo);
    _todos = [..._todos]..[index] = updatedTodo;
    notifyListeners();
  }

  Future<void> changeStatus(String id, TodoStatus status) async {
    final todo = _findTodo(id);
    _validateTransition(todo.status, status);
    await _update(id, todo.copyWith(status: status, lastModified: _clock()));
  }

  Future<void> setCompleted(String id, bool completed) => changeStatus(
    id,
    completed ? TodoStatus.completed : TodoStatus.notStarted,
  );

  Future<void> changePriority(String id, TodoPriority priority) async {
    final todo = _findTodo(id);
    await _update(
      id,
      todo.copyWith(priority: priority, lastModified: _clock()),
    );
  }

  Future<Subtask> addSubtask(String parentId, SubtaskInput input) async {
    final parent = _findTodo(parentId);
    final subtask = Subtask(
      id: _newSubtaskId(),
      title: input.title,
      description: input.description,
      status: input.status,
      priority: input.priority,
      dueDate: input.dueDate,
    );
    await _update(
      parentId,
      parent.copyWith(
        subtasks: [...parent.subtasks, subtask],
        lastModified: _clock(),
      ),
    );
    return subtask;
  }

  Future<void> updateSubtask(
    String parentId,
    String subtaskId,
    SubtaskInput input,
  ) async {
    final parent = _findTodo(parentId);
    final index = parent.subtasks.indexWhere(
      (subtask) => subtask.id == subtaskId,
    );
    if (index == -1) {
      throw TodoNotFoundException(subtaskId);
    }
    final updatedSubtasks = [...parent.subtasks];
    updatedSubtasks[index] = Subtask(
      id: subtaskId,
      title: input.title,
      description: input.description,
      status: input.status,
      priority: input.priority,
      dueDate: input.dueDate,
    );
    await _update(
      parentId,
      parent.copyWith(subtasks: updatedSubtasks, lastModified: _clock()),
    );
  }

  Future<void> deleteSubtask(String parentId, String subtaskId) async {
    final parent = _findTodo(parentId);
    if (!parent.subtasks.any((subtask) => subtask.id == subtaskId)) {
      throw TodoNotFoundException(subtaskId);
    }
    await _update(
      parentId,
      parent.copyWith(
        subtasks: parent.subtasks
            .where((subtask) => subtask.id != subtaskId)
            .toList(),
        lastModified: _clock(),
      ),
    );
  }

  Future<void> setSubtaskCompleted(
    String parentId,
    String subtaskId,
    bool completed,
  ) async {
    final parent = _findTodo(parentId);
    final index = parent.subtasks.indexWhere(
      (subtask) => subtask.id == subtaskId,
    );
    if (index == -1) {
      throw TodoNotFoundException(subtaskId);
    }
    final updatedSubtasks = [...parent.subtasks];
    updatedSubtasks[index] = updatedSubtasks[index].copyWith(
      status: completed ? TodoStatus.completed : TodoStatus.notStarted,
    );
    await _update(
      parentId,
      parent.copyWith(subtasks: updatedSubtasks, lastModified: _clock()),
    );
  }

  Future<void> reorderSubtasks(
    String parentId,
    int oldIndex,
    int newIndex,
  ) async {
    final parent = _findTodo(parentId);
    if (oldIndex < 0 ||
        oldIndex >= parent.subtasks.length ||
        newIndex < 0 ||
        newIndex >= parent.subtasks.length) {
      throw RangeError('Subtask reorder indices are out of range.');
    }
    final reordered = [...parent.subtasks];
    final subtask = reordered.removeAt(oldIndex);
    reordered.insert(newIndex, subtask);
    await _update(
      parentId,
      parent.copyWith(subtasks: reordered, lastModified: _clock()),
    );
  }

  Future<ChecklistTemplate> saveChecklistTemplate(
    String parentId,
    String name,
  ) async {
    final parent = _findTodo(parentId);
    if (parent.subtasks.isEmpty) {
      throw ArgumentError('Add subtasks before saving a checklist template.');
    }
    final template = ChecklistTemplate(
      id: _newTemplateId(),
      name: name,
      subtasks: parent.subtasks,
    );
    _checklistTemplates.add(template);
    notifyListeners();
    return template;
  }

  Future<void> applyChecklistTemplate(
    String parentId,
    String templateId,
  ) async {
    final template = _checklistTemplates.firstWhere(
      (item) => item.id == templateId,
      orElse: () => throw TodoNotFoundException(templateId),
    );
    final parent = _findTodo(parentId);
    final templatedSubtasks = template.subtasks.map(
      (subtask) => Subtask(
        id: _newSubtaskId(),
        title: subtask.title,
        description: subtask.description,
        priority: subtask.priority,
        dueDate: subtask.dueDate,
      ),
    );
    await _update(
      parentId,
      parent.copyWith(
        subtasks: [...parent.subtasks, ...templatedSubtasks],
        lastModified: _clock(),
      ),
    );
  }

  void deleteChecklistTemplate(String templateId) {
    final index = _checklistTemplates.indexWhere(
      (template) => template.id == templateId,
    );
    if (index == -1) {
      throw TodoNotFoundException(templateId);
    }
    _checklistTemplates.removeAt(index);
    notifyListeners();
  }

  Future<void> setImportant(String id, bool value) async {
    final todo = _findTodo(id);
    await _update(
      id,
      todo.copyWith(
        isImportant: value,
        isPinned: value ? todo.isPinned : false,
        lastModified: _clock(),
      ),
    );
  }

  Future<void> setFavourite(String id, bool value) async {
    final todo = _findTodo(id);
    await _update(
      id,
      todo.copyWith(isFavourite: value, lastModified: _clock()),
    );
  }

  Future<void> setPinned(String id, bool value) async {
    final todo = _findTodo(id);
    await _update(
      id,
      todo.copyWith(
        isPinned: value,
        isImportant: value || todo.isImportant,
        lastModified: _clock(),
      ),
    );
  }

  Future<void> quickReschedule(String id, DateTime? dueDate) async {
    final todo = _findTodo(id);
    _validateScheduleDates(todo.startDate, dueDate);
    await _update(
      id,
      todo.copyWith(
        dueDate: dueDate,
        clearDueDate: dueDate == null,
        lastModified: _clock(),
      ),
    );
  }

  Future<void> addNote(String id, String note) async {
    final trimmedNote = note.trim();
    if (trimmedNote.isEmpty) {
      throw ArgumentError.value(note, 'note', 'Note cannot be empty.');
    }
    final todo = _findTodo(id);
    final updatedNotes = todo.notes == null
        ? trimmedNote
        : '${todo.notes}\n$trimmedNote';
    await _update(
      id,
      todo.copyWith(notes: updatedNotes, lastModified: _clock()),
    );
  }

  Future<void> deleteTodo(String id) async {
    final todo = _findTodo(id);
    await _repository.deleteTodo(id);
    _todos = _todos.where((task) => task.id != id).toList();
    _deletedTodos.add(todo);
    notifyListeners();
  }

  Future<Todo?> undoDeletion() async {
    if (_deletedTodos.isEmpty) {
      return null;
    }
    return restoreDeletedTask(_deletedTodos.last.id);
  }

  Future<Todo> restoreDeletedTask(String id) async {
    final index = _deletedTodos.indexWhere((todo) => todo.id == id);
    if (index == -1) {
      throw TodoNotFoundException(id);
    }
    final todo = _deletedTodos[index];
    await _repository.addTodo(todo);
    _deletedTodos.removeAt(index);
    _todos = [..._todos, todo];
    notifyListeners();
    return todo;
  }

  Todo _createTodo(TodoInput input) =>
      _fromInput(_newId(), input, lastModified: _clock());

  Todo _fromInput(
    String id,
    TodoInput input, {
    required DateTime lastModified,
  }) {
    return Todo(
      id: id,
      title: input.title,
      description: input.description,
      status: input.status,
      priority: input.priority,
      category: input.category,
      startDate: input.startDate,
      dueDate: input.dueDate,
      startTime: input.startTime,
      endTime: input.endTime,
      estimatedDuration: input.estimatedDuration,
      notes: input.notes,
      tags: input.tags,
      isImportant: input.isImportant || input.isPinned,
      isFavourite: input.isFavourite,
      isPinned: input.isPinned,
      lastModified: lastModified,
    );
  }

  String _newId() {
    final timestamp = _clock().microsecondsSinceEpoch;
    var id = timestamp.toString();
    var suffix = 0;
    while (_todos.any((todo) => todo.id == id) ||
        _deletedTodos.any((todo) => todo.id == id)) {
      id = '$timestamp-${++suffix}';
    }

    return id;
  }

  String _newSubtaskId() {
    final timestamp = _clock().microsecondsSinceEpoch;
    var id = 'subtask-$timestamp-${_subtaskIdSequence++}';
    while (_todos.any(
          (todo) => todo.subtasks.any((subtask) => subtask.id == id),
        ) ||
        _deletedTodos.any(
          (todo) => todo.subtasks.any((subtask) => subtask.id == id),
        )) {
      id = 'subtask-$timestamp-${_subtaskIdSequence++}';
    }
    return id;
  }

  String _newTemplateId() {
    final timestamp = _clock().microsecondsSinceEpoch;
    var id = 'checklist-$timestamp';
    var suffix = 0;
    while (_checklistTemplates.any((template) => template.id == id)) {
      id = 'checklist-$timestamp-${++suffix}';
    }
    return id;
  }

  Todo _findTodo(String id) {
    for (final todo in _todos) {
      if (todo.id == id) {
        return todo;
      }
    }
    throw TodoNotFoundException(id);
  }

  Future<void> _update(String id, Todo updatedTodo) async {
    final index = _todos.indexWhere((todo) => todo.id == id);
    if (index == -1) {
      throw TodoNotFoundException(id);
    }
    await _repository.updateTodo(updatedTodo);
    _todos = [..._todos]..[index] = updatedTodo;
    notifyListeners();
  }

  void _validateTransition(TodoStatus from, TodoStatus to) {
    if (!from.canTransitionTo(to)) {
      throw InvalidTodoTransitionException(from.label, to.label);
    }
  }

  void _validateScheduleDates(DateTime? startDate, DateTime? dueDate) {
    if (startDate != null && dueDate != null && dueDate.isBefore(startDate)) {
      throw ArgumentError('Due date cannot be before the start date.');
    }
  }
}
