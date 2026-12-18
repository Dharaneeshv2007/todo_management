import 'package:flutter/foundation.dart';

import '../models/todo.dart';
import '../models/todo_category.dart';
import '../models/checklist_template.dart';
import '../models/task_category.dart';
import '../models/todo_project.dart';
import '../models/todo_tag.dart';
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

  void setProjectFilter(String? value) {
    if (_projectFilterId == value) return;
    _projectFilterId = value;
    notifyListeners();
  }

  void setCategoryFilter(String? value) {
    if (_categoryFilterId == value) return;
    _categoryFilterId = value;
    notifyListeners();
  }

  void setTagFilter(String? value) {
    if (_tagFilterId == value) return;
    _tagFilterId = value;
    notifyListeners();
  }

  List<Todo> tasksForProject(String projectId) => List<Todo>.unmodifiable(
    _todos.where((todo) => todo.projectId == projectId),
  );

  List<Todo> tasksForCategory(String categoryId) => List<Todo>.unmodifiable(
    _todos.where((todo) => _effectiveCategoryId(todo) == categoryId),
  );

  int categoryTaskCount(String categoryId) =>
      tasksForCategory(categoryId).length +
      _deletedTodos
          .where((todo) => _effectiveCategoryId(todo) == categoryId)
          .length;

  List<Todo> tasksForTag(String tagId) => List<Todo>.unmodifiable(
    _todos.where(
      (todo) =>
          todo.tagIds.contains(tagId) ||
          todo.tags.any(
            (name) => _tagById(tagId)?.name.toLowerCase() == name.toLowerCase(),
          ),
    ),
  );

  int taskCountForTag(String tagId) => tasksForTag(tagId).length;

  Future<TodoProject> createProject({
    required String name,
    String description = '',
    int colorValue = 0xFF6750A4,
    int iconCodePoint = 0xe8b8,
    DateTime? deadline,
  }) async {
    _ensureUniqueName(
      name,
      _projects.map((project) => project.name),
      'project',
    );
    final project = TodoProject(
      id: _newManagementId('project'),
      name: name,
      description: description,
      colorValue: colorValue,
      iconCodePoint: iconCodePoint,
      deadline: deadline,
    );
    _projects.add(project);
    notifyListeners();
    return project;
  }

  void updateProject(String id, TodoProject updatedProject) {
    final index = _projects.indexWhere((project) => project.id == id);
    if (index == -1) throw TodoNotFoundException(id);
    if (updatedProject.id != id) {
      throw ArgumentError('Project ID cannot be changed.');
    }
    _ensureUniqueName(
      updatedProject.name,
      _projects
          .where((project) => project.id != id)
          .map((project) => project.name),
      'project',
    );
    _projects[index] = updatedProject;
    notifyListeners();
  }

  Future<void> deleteProject(String id) async {
    final index = _projects.indexWhere((project) => project.id == id);
    if (index == -1) throw TodoNotFoundException(id);
    final affected = _todos
        .where((todo) => todo.projectId == id)
        .map(
          (todo) => todo.copyWith(clearProject: true, lastModified: _clock()),
        )
        .toList();
    for (final todo in affected) {
      await _repository.updateTodo(todo);
    }
    for (final todo in affected) {
      final todoIndex = _todos.indexWhere((item) => item.id == todo.id);
      _todos[todoIndex] = todo;
    }
    for (
      var deletedIndex = 0;
      deletedIndex < _deletedTodos.length;
      deletedIndex++
    ) {
      final todo = _deletedTodos[deletedIndex];
      if (todo.projectId == id) {
        _deletedTodos[deletedIndex] = todo.copyWith(clearProject: true);
      }
    }
    _projects.removeAt(index);
    if (_projectFilterId == id) _projectFilterId = null;
    notifyListeners();
  }

  void archiveProject(String id, bool archived) {
    final index = _projects.indexWhere((project) => project.id == id);
    if (index == -1) throw TodoNotFoundException(id);
    _projects[index] = _projects[index].copyWith(isArchived: archived);
    if (archived && _projectFilterId == id) _projectFilterId = null;
    notifyListeners();
  }

  TaskCategory createCategory({
    required String name,
    required int colorValue,
    required int iconCodePoint,
  }) {
    _ensureUniqueName(
      name,
      _categories.map((category) => category.name),
      'category',
    );
    final category = TaskCategory(
      id: _newManagementId('category'),
      name: name.trim(),
      colorValue: colorValue,
      iconCodePoint: iconCodePoint,
    );
    _categories.add(category);
    notifyListeners();
    return category;
  }

  void updateCategory(String id, TaskCategory updatedCategory) {
    final index = _categories.indexWhere((category) => category.id == id);
    if (index == -1) throw TodoNotFoundException(id);
    if (updatedCategory.id != id) {
      throw ArgumentError('Category ID cannot be changed.');
    }
    _ensureUniqueName(
      updatedCategory.name,
      _categories
          .where((category) => category.id != id)
          .map((category) => category.name),
      'category',
    );
    _categories[index] = updatedCategory;
    notifyListeners();
  }

  void deleteCategory(String id) {
    final index = _categories.indexWhere((category) => category.id == id);
    if (index == -1) throw TodoNotFoundException(id);
    if (id == 'general') {
      throw const TodoRepositoryException(
        'The General category is required for new tasks.',
      );
    }
    final assignedCount = categoryTaskCount(id);
    if (assignedCount > 0) {
      throw TodoRepositoryException(
        'This category has $assignedCount task(s). Reassign them before deleting it.',
      );
    }
    _categories.removeAt(index);
    if (_categoryFilterId == id) _categoryFilterId = null;
    notifyListeners();
  }

  TodoTag createTag(String name) {
    _ensureUniqueName(name, _tags.map((tag) => tag.name), 'tag');
    final tag = TodoTag(id: _newManagementId('tag'), name: name);
    _tags.add(tag);
    notifyListeners();
    return tag;
  }

  Future<void> updateTag(String id, String name) async {
    final tagIndex = _tags.indexWhere((tag) => tag.id == id);
    if (tagIndex == -1) throw TodoNotFoundException(id);
    _ensureUniqueName(
      name,
      _tags.where((tag) => tag.id != id).map((tag) => tag.name),
      'tag',
    );
    final oldName = _tags[tagIndex].name;
    final updatedTag = _tags[tagIndex].copyWith(name: name);
    final updatedTodos = _todos
        .where((todo) => todo.tagIds.contains(id))
        .map(
          (todo) => todo.copyWith(
            tags: todo.tags
                .map((item) => item == oldName ? updatedTag.name : item)
                .toList(),
            lastModified: _clock(),
          ),
        )
        .toList();
    for (final todo in updatedTodos) {
      await _repository.updateTodo(todo);
    }
    for (final todo in updatedTodos) {
      _todos[_todos.indexWhere((item) => item.id == todo.id)] = todo;
    }
    for (var index = 0; index < _deletedTodos.length; index++) {
      final todo = _deletedTodos[index];
      if (todo.tagIds.contains(id)) {
        _deletedTodos[index] = todo.copyWith(
          tags: todo.tags
              .map((item) => item == oldName ? updatedTag.name : item)
              .toList(),
        );
      }
    }
    _tags[tagIndex] = updatedTag;
    notifyListeners();
  }

  Future<void> deleteTag(String id) async {
    final tagIndex = _tags.indexWhere((tag) => tag.id == id);
    if (tagIndex == -1) throw TodoNotFoundException(id);
    final tagName = _tags[tagIndex].name;
    final updatedTodos = _todos
        .where(
          (todo) =>
              todo.tagIds.contains(id) ||
              todo.tags.any(
                (name) => name.toLowerCase() == tagName.toLowerCase(),
              ),
        )
        .map(
          (todo) => todo.copyWith(
            tags: todo.tags
                .where((name) => name.toLowerCase() != tagName.toLowerCase())
                .toList(),
            tagIds: todo.tagIds.where((tagId) => tagId != id).toList(),
            lastModified: _clock(),
          ),
        )
        .toList();
    for (final todo in updatedTodos) {
      await _repository.updateTodo(todo);
    }
    for (final todo in updatedTodos) {
      _todos[_todos.indexWhere((item) => item.id == todo.id)] = todo;
    }
    for (var index = 0; index < _deletedTodos.length; index++) {
      final todo = _deletedTodos[index];
      if (todo.tagIds.contains(id) ||
          todo.tags.any(
            (name) => name.toLowerCase() == tagName.toLowerCase(),
          )) {
        _deletedTodos[index] = todo.copyWith(
          tags: todo.tags
              .where((name) => name.toLowerCase() != tagName.toLowerCase())
              .toList(),
          tagIds: todo.tagIds.where((tagId) => tagId != id).toList(),
        );
      }
    }
    _tags.removeAt(tagIndex);
    if (_tagFilterId == id) _tagFilterId = null;
    notifyListeners();
  }

  Future<void> assignTags(String taskId, List<String> tagIds) async {
    final todo = _findTodo(taskId);
    final uniqueIds = tagIds.toSet().toList();
    final assignedTags = uniqueIds.map((id) {
      final tag = _tagById(id);
      if (tag == null) throw TodoNotFoundException(id);
      return tag;
    }).toList();
    await _update(
      taskId,
      todo.copyWith(
        tagIds: uniqueIds,
        tags: assignedTags.map((tag) => tag.name).toList(),
        lastModified: _clock(),
      ),
    );
  }

  Future<void> removeTagFromTask(String taskId, String tagId) async {
    final todo = _findTodo(taskId);
    final tag = _tagById(tagId);
    if (tag == null) throw TodoNotFoundException(tagId);
    await assignTags(taskId, todo.tagIds.where((id) => id != tagId).toList());
  }

  TodoController._(this._repository, this._queryService, this._clock);

  final TodoRepository _repository;
  final TodoQueryService _queryService;
  final DateTime Function() _clock;
  List<Todo> _todos = [];
  final List<Todo> _deletedTodos = [];
  final List<ChecklistTemplate> _checklistTemplates = [];
  final List<TodoProject> _projects = [];
  final List<TaskCategory> _categories = [...TaskCategory.predefined];
  final List<TodoTag> _tags = [];
  String _searchQuery = '';
  TodoFilterOption _filter = TodoFilterOption.all;
  TodoSortOption _sort = TodoSortOption.defaultOrder;
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _loadError;
  int _subtaskIdSequence = 0;
  int _managementIdSequence = 0;
  String? _projectFilterId;
  String? _categoryFilterId;
  String? _tagFilterId;

  List<Todo> get todos => List<Todo>.unmodifiable(_todos);
  List<Todo> get deletedTodos => List<Todo>.unmodifiable(_deletedTodos);
  List<TodoProject> get projects => List<TodoProject>.unmodifiable(_projects);
  List<TodoProject> get activeProjects => List<TodoProject>.unmodifiable(
    _projects.where((project) => !project.isArchived),
  );
  List<TaskCategory> get categories =>
      List<TaskCategory>.unmodifiable(_categories);
  List<TodoTag> get tags => List<TodoTag>.unmodifiable(_tags);
  List<ChecklistTemplate> get checklistTemplates =>
      List<ChecklistTemplate>.unmodifiable(_checklistTemplates);
  String get searchQuery => _searchQuery;
  TodoFilterOption get filter => _filter;
  TodoSortOption get sort => _sort;
  String? get projectFilterId => _projectFilterId;
  String? get categoryFilterId => _categoryFilterId;
  String? get tagFilterId => _tagFilterId;
  bool get isLoading => _isLoading;
  String? get loadError => _loadError;

  List<Todo> get visibleTodos {
    final categoryNames = {
      for (final category in _categories) category.id: category.name,
    };
    final projectNames = {
      for (final project in _projects) project.id: project.name,
    };
    return _queryService
        .query(
          todos: _todos,
          searchQuery: _searchQuery,
          filter: _filter,
          sort: _sort,
          now: _clock(),
          categoryNames: categoryNames,
          projectNames: projectNames,
        )
        .where(
          (todo) =>
              (_projectFilterId == null ||
                  todo.projectId == _projectFilterId) &&
              (_categoryFilterId == null ||
                  _effectiveCategoryId(todo) == _categoryFilterId) &&
              (_tagFilterId == null ||
                  todo.tagIds.contains(_tagFilterId) ||
                  todo.tags.any(
                    (name) =>
                        _tagById(_tagFilterId!)?.name.toLowerCase() ==
                        name.toLowerCase(),
                  )),
        )
        .toList();
  }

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
      for (final todo in _todos) {
        for (final name in todo.tags) {
          _findOrCreateTag(name);
        }
      }
      _todos = _todos
          .map(
            (todo) => todo.copyWith(
              tagIds: todo.tagIds.isEmpty
                  ? todo.tags
                        .map(_tagByName)
                        .whereType<TodoTag>()
                        .map((tag) => tag.id)
                        .toList()
                  : todo.tagIds,
              categoryId: todo.categoryId ?? todo.category.name,
            ),
          )
          .toList();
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
    final updatedTodo = _fromInput(id, input, lastModified: _clock()).copyWith(
      subtasks: existingTodo.subtasks,
      projectId: input.replaceProjectAssignment
          ? input.projectId
          : input.projectId ?? existingTodo.projectId,
      clearProject: input.replaceProjectAssignment && input.projectId == null,
      categoryId: input.categoryId ?? existingTodo.categoryId,
    );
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
    if (input.projectId != null &&
        !_projects.any((project) => project.id == input.projectId)) {
      throw TodoNotFoundException(input.projectId!);
    }
    final assignedTags = input.tagIds.isNotEmpty
        ? input.tagIds.map((id) {
            final tag = _tagById(id);
            if (tag == null) throw TodoNotFoundException(id);
            return tag;
          }).toList()
        : input.tags.map(_findOrCreateTag).toList();
    final categoryId = input.categoryId ?? input.category.name;
    if (!_categories.any((category) => category.id == categoryId)) {
      throw TodoNotFoundException(categoryId);
    }
    return Todo(
      id: id,
      title: input.title,
      description: input.description,
      status: input.status,
      priority: input.priority,
      category: _legacyCategory(categoryId, input.category),
      categoryId: categoryId,
      startDate: input.startDate,
      dueDate: input.dueDate,
      startTime: input.startTime,
      endTime: input.endTime,
      estimatedDuration: input.estimatedDuration,
      notes: input.notes,
      tags: assignedTags.map((tag) => tag.name).toList(),
      tagIds: assignedTags.map((tag) => tag.id).toList(),
      projectId: input.projectId,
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

  String _newManagementId(String type) =>
      '$type-${_clock().microsecondsSinceEpoch}-${_managementIdSequence++}';

  void _ensureUniqueName(String name, Iterable<String> existing, String kind) {
    final normalized = name.trim().toLowerCase();
    if (normalized.isEmpty) {
      throw ArgumentError('$kind name cannot be empty.');
    }
    if (existing.any((value) => value.toLowerCase() == normalized)) {
      throw ArgumentError('A $kind with this name already exists.');
    }
  }

  TodoTag _findOrCreateTag(String name) {
    final normalized = name.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('Tag name cannot be empty.');
    }
    final existing = _tagByName(normalized);
    if (existing != null) return existing;
    final tag = TodoTag(id: _newManagementId('tag'), name: normalized);
    _tags.add(tag);
    return tag;
  }

  TodoTag? _tagByName(String name) {
    for (final tag in _tags) {
      if (tag.name.toLowerCase() == name.trim().toLowerCase()) return tag;
    }
    return null;
  }

  TodoTag? _tagById(String id) {
    for (final tag in _tags) {
      if (tag.id == id) return tag;
    }
    return null;
  }

  String _effectiveCategoryId(Todo todo) =>
      todo.categoryId ?? todo.category.name;

  TodoCategory _legacyCategory(String id, TodoCategory fallback) {
    for (final category in TodoCategory.values) {
      if (category.name == id) return category;
    }
    return fallback;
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
