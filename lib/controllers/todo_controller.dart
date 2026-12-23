import 'package:flutter/foundation.dart';

import '../models/todo.dart';
import '../models/task_activity_event.dart';
import '../models/eisenhower_quadrant.dart';
import '../models/todo_category.dart';
import '../models/checklist_template.dart';
import '../models/task_category.dart';
import '../models/todo_project.dart';
import '../models/todo_tag.dart';
import '../models/calendar_view.dart';
import '../models/recurrence_rule.dart';
import '../models/task_reminder.dart';
import '../models/todo_filter_option.dart';
import '../models/todo_filter_configuration.dart';
import '../models/todo_input.dart';
import '../models/todo_priority.dart';
import '../models/todo_sort_option.dart';
import '../models/todo_status.dart';
import '../models/subtask.dart';
import '../models/subtask_input.dart';
import '../repositories/todo_repository.dart';
import '../services/todo_query_service.dart';
import '../services/calendar_schedule_service.dart';
import '../services/reminder_schedule_service.dart';
import '../services/scheduling_service.dart';

class TodoController extends ChangeNotifier {
  static const int _maxOperationHistory = 100;

  factory TodoController({
    required TodoRepository repository,
    TodoQueryService queryService = const TodoQueryService(),
    CalendarScheduleService calendarScheduleService =
        const CalendarScheduleService(),
    SchedulingService schedulingService = const SchedulingService(),
    ReminderScheduleService reminderScheduleService =
        const ReminderScheduleService(),
    DateTime Function()? clock,
  }) {
    return TodoController._(
      repository,
      queryService,
      calendarScheduleService,
      schedulingService,
      reminderScheduleService,
      clock ?? DateTime.now,
    );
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
    await _persistTaskUpdatesAtomically(affected);
    for (final todo in affected) {
      final todoIndex = _todos.indexWhere((item) => item.id == todo.id);
      final previousTodo = _todos[todoIndex];
      _todos[todoIndex] = todo;
      _recordActivityChanges(previousTodo, todo);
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
    _clearOperationHistory();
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
    _clearOperationHistory();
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
    await _persistTaskUpdatesAtomically(updatedTodos);
    for (final todo in updatedTodos) {
      final index = _todos.indexWhere((item) => item.id == todo.id);
      final previousTodo = _todos[index];
      _todos[index] = todo;
      _recordActivityChanges(previousTodo, todo);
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
    _clearOperationHistory();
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
    await _persistTaskUpdatesAtomically(updatedTodos);
    for (final todo in updatedTodos) {
      final index = _todos.indexWhere((item) => item.id == todo.id);
      final previousTodo = _todos[index];
      _todos[index] = todo;
      _recordActivityChanges(previousTodo, todo);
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
    _clearOperationHistory();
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

  TodoController._(
    this._repository,
    this._queryService,
    this._calendarScheduleService,
    this._schedulingService,
    this._reminderScheduleService,
    this._clock,
  );

  final TodoRepository _repository;
  final TodoQueryService _queryService;
  final CalendarScheduleService _calendarScheduleService;
  final SchedulingService _schedulingService;
  final ReminderScheduleService _reminderScheduleService;
  final DateTime Function() _clock;
  List<Todo> _todos = [];
  final List<Todo> _deletedTodos = [];
  final Map<String, DateTime> _deletedAt = {};
  final List<_TaskOperation> _undoStack = [];
  final List<_TaskOperation> _redoStack = [];
  final List<TaskActivityEvent> _activityHistory = [];
  _TaskSnapshot? _batchSnapshot;
  final List<ChecklistTemplate> _checklistTemplates = [];
  final List<TodoProject> _projects = [];
  final List<TaskCategory> _categories = [...TaskCategory.predefined];
  final List<TodoTag> _tags = [];
  String _searchQuery = '';
  final List<String> _recentSearches = [];
  final List<SavedTodoFilter> _savedFilters = [];
  final Set<TodoFilterOption> _advancedFilters = {};
  int _savedFilterSequence = 0;
  TodoFilterOption _filter = TodoFilterOption.all;
  TodoSortOption _sort = TodoSortOption.defaultOrder;
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _loadError;
  int _subtaskIdSequence = 0;
  int _managementIdSequence = 0;
  final Set<String> _creatingOccurrenceKeys = {};
  String? _projectFilterId;
  String? _categoryFilterId;
  String? _tagFilterId;
  CalendarView _calendarView = CalendarView.all;

  List<Todo> get todos => List<Todo>.unmodifiable(_todos);
  List<Todo> get deletedTodos => List<Todo>.unmodifiable(_deletedTodos);
  List<Todo> get archivedTodos =>
      List<Todo>.unmodifiable(_todos.where((todo) => todo.isArchived));
  List<TaskActivityEvent> get activityHistory =>
      List<TaskActivityEvent>.unmodifiable(_activityHistory.reversed);
  bool get canUndo => _undoStack.isNotEmpty;
  bool get canRedo => _redoStack.isNotEmpty;
  DateTime? deletedAt(String id) => _deletedAt[id];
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
  List<String> get recentSearches => List.unmodifiable(_recentSearches);
  List<SavedTodoFilter> get savedFilters => List.unmodifiable(_savedFilters);
  Set<TodoFilterOption> get advancedFilters =>
      Set.unmodifiable(_advancedFilters);
  TodoFilterOption get filter => _filter;
  TodoSortOption get sort => _sort;
  CalendarView get calendarView => _calendarView;
  String? get projectFilterId => _projectFilterId;
  String? get categoryFilterId => _categoryFilterId;
  String? get tagFilterId => _tagFilterId;
  bool get isLoading => _isLoading;
  String? get loadError => _loadError;
  List<ScheduledReminder> get scheduledReminders =>
      _reminderScheduleService.calculate(
        _todos.where(
          (todo) =>
              !todo.isArchived &&
              !todo.completed &&
              todo.status != TodoStatus.cancelled,
        ),
      );
  List<Todo> get tasksScheduledToday =>
      _calendarScheduleService.forDay(_unarchivedTodos, _clock());
  List<Todo> get tasksScheduledTomorrow => _calendarScheduleService.forDay(
    _unarchivedTodos,
    _schedulingService.addCalendarDays(_clock(), 1),
  );
  List<Todo> get weeklySchedule =>
      _calendarScheduleService.forWeek(_unarchivedTodos, _clock());
  List<Todo> get monthlySchedule =>
      _calendarScheduleService.forMonth(_unarchivedTodos, _clock());
  List<Todo> get upcomingDeadlines => _calendarScheduleService
      .upcomingDeadlines(_unarchivedTodos, now: _clock());

  List<Todo> get _unarchivedTodos =>
      _todos.where((todo) => !todo.isArchived).toList();

  List<Todo> get visibleTodos {
    final categoryNames = {
      for (final category in _categories) category.id: category.name,
    };
    final projectNames = {
      for (final project in _projects) project.id: project.name,
    };
    final tagNames = {for (final tag in _tags) tag.id: tag.name};
    return _queryService
        .query(
          todos: _todos,
          searchQuery: _searchQuery,
          filter: _filter,
          filters: _advancedFilters,
          sort: _sort,
          now: _clock(),
          categoryNames: categoryNames,
          projectNames: projectNames,
          tagNames: tagNames,
          projectFilterId: _projectFilterId,
          categoryFilterId: _categoryFilterId,
          tagFilterId: _tagFilterId,
        )
        .toList();
  }

  List<Todo> get displayedTodos {
    final visible = visibleTodos;
    final now = _clock();
    return switch (_calendarView) {
      CalendarView.all => visible,
      CalendarView.today => _calendarScheduleService.forDay(visible, now),
      CalendarView.tomorrow => _calendarScheduleService.forDay(
        visible,
        _schedulingService.addCalendarDays(now, 1),
      ),
      CalendarView.week => _calendarScheduleService.forWeek(visible, now),
      CalendarView.month => _calendarScheduleService.forMonth(visible, now),
      CalendarView.upcomingDeadlines =>
        _calendarScheduleService.upcomingDeadlines(visible, now: now),
    };
  }

  List<Todo> get overdueTodos => _query(TodoFilterOption.overdue);
  List<Todo> get dueTodayTodos => _query(TodoFilterOption.dueToday);
  List<Todo> get upcomingTodos => _query(TodoFilterOption.upcoming);
  List<Todo> get recentlyModifiedTodos =>
      _query(TodoFilterOption.recentlyModified);
  List<Todo> todosForFilter(TodoFilterOption value) => _query(value);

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

  void recordSearch() {
    final value = _searchQuery.trim();
    if (value.isEmpty) return;
    _recentSearches.removeWhere(
      (search) => search.toLowerCase() == value.toLowerCase(),
    );
    _recentSearches.insert(0, value);
    if (_recentSearches.length > 10) _recentSearches.removeLast();
    notifyListeners();
  }

  void clearSearchHistory() {
    if (_recentSearches.isEmpty) return;
    _recentSearches.clear();
    notifyListeners();
  }

  void toggleAdvancedFilter(TodoFilterOption value) {
    if (value == TodoFilterOption.all) return;
    if (!_advancedFilters.add(value)) _advancedFilters.remove(value);
    notifyListeners();
  }

  void setAdvancedFilters(Set<TodoFilterOption> values) {
    _advancedFilters
      ..clear()
      ..addAll(values.where((value) => value != TodoFilterOption.all));
    notifyListeners();
  }

  void clearAllFilters() {
    _filter = TodoFilterOption.all;
    _advancedFilters.clear();
    _projectFilterId = null;
    _categoryFilterId = null;
    _tagFilterId = null;
    _calendarView = CalendarView.all;
    notifyListeners();
  }

  SavedTodoFilter saveCurrentFilter(String name) {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Filter name cannot be empty.');
    }
    if (_savedFilters.any(
      (saved) => saved.name.toLowerCase() == trimmedName.toLowerCase(),
    )) {
      throw ArgumentError.value(name, 'name', 'Filter name already exists.');
    }
    final saved = SavedTodoFilter(
      id: 'saved-filter-${++_savedFilterSequence}',
      name: trimmedName,
      configuration: TodoFilterConfiguration(
        filter: _filter,
        filters: _advancedFilters,
        sort: _sort,
        projectId: _projectFilterId,
        categoryId: _categoryFilterId,
        tagId: _tagFilterId,
      ),
    );
    _savedFilters.add(saved);
    notifyListeners();
    return saved;
  }

  void applySavedFilter(String id) {
    final saved = _savedFilters.where((item) => item.id == id).firstOrNull;
    if (saved == null) throw TodoNotFoundException(id);
    final configuration = saved.configuration;
    _filter = configuration.filter;
    _advancedFilters
      ..clear()
      ..addAll(configuration.filters);
    _sort = configuration.sort;
    _projectFilterId = configuration.projectId;
    _categoryFilterId = configuration.categoryId;
    _tagFilterId = configuration.tagId;
    notifyListeners();
  }

  void deleteSavedFilter(String id) {
    final index = _savedFilters.indexWhere((item) => item.id == id);
    if (index == -1) throw TodoNotFoundException(id);
    _savedFilters.removeAt(index);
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

  void setCalendarView(CalendarView value) {
    if (_calendarView == value) return;
    _calendarView = value;
    notifyListeners();
  }

  Future<Todo> addTodo(TodoInput input) async {
    return _runAtomicTaskOperation('Create task', () async {
      final task = _createTodo(input);
      await _repository.addTodo(task);
      _todos = [..._todos, task];
      _recordActivity(task, TaskActivityType.created);
      if (task.completed) {
        _recordActivity(task, TaskActivityType.completed);
        await _createNextRecurringOccurrence(task);
      }
      notifyListeners();
      return task;
    });
  }

  Future<Todo> createQuickTask(String title) => addTodo(
    TodoInput(
      title: title,
      description: '',
      priority: TodoPriority.medium,
      category: TodoCategory.general,
    ),
  );

  Future<Todo> duplicateTask(
    String id, {
    bool includeSubtasks = true,
    bool copyReminders = true,
    bool copyRecurrence = true,
  }) async {
    final before = _captureSnapshot();
    final original = _findTodo(id);
    final input = TodoInput.fromTodo(original).copyWith(
      status: TodoStatus.notStarted,
      isPinned: false,
      reminders: copyReminders ? original.reminders : const [],
      clearRecurrenceRule: !copyRecurrence,
      clearRecurrenceSeriesId: !copyRecurrence,
    );
    final created = _createTodo(input);
    final duplicate = created.copyWith(
      subtasks: includeSubtasks
          ? original.subtasks
                .map(
                  (subtask) => Subtask(
                    id: _newSubtaskId(),
                    title: subtask.title,
                    description: subtask.description,
                    priority: subtask.priority,
                    dueDate: subtask.dueDate,
                  ),
                )
                .toList()
          : const [],
      occurrenceIndex: 0,
      recurrenceSeriesId: created.recurrenceRule == null ? null : created.id,
      clearRecurrenceSeriesId: created.recurrenceRule == null,
      actualCompletedAt: null,
      clearActualCompletedAt: true,
    );
    await _repository.addTodo(duplicate);
    _todos = [..._todos, duplicate];
    _recordTaskOperation('Duplicate task', before);
    _recordActivity(duplicate, TaskActivityType.created);
    notifyListeners();
    return duplicate;
  }

  Future<void> updateTodo(
    String id,
    TodoInput input,
  ) => _runAtomicTaskOperation('Edit task', () async {
    final index = _todos.indexWhere((todo) => todo.id == id);
    if (index == -1) {
      throw TodoNotFoundException(id);
    }
    final existingTodo = _todos[index];
    _validateTransition(existingTodo.status, input.status);
    final updatedTodo = _fromInput(id, input, lastModified: _clock()).copyWith(
      createdAt: existingTodo.createdAt,
      subtasks: existingTodo.subtasks,
      isArchived: existingTodo.isArchived,
      matrixQuadrant: existingTodo.matrixQuadrant,
      projectId: input.replaceProjectAssignment
          ? input.projectId
          : input.projectId ?? existingTodo.projectId,
      clearProject: input.replaceProjectAssignment && input.projectId == null,
      categoryId: input.categoryId ?? existingTodo.categoryId,
      actualCompletedAt: input.status == TodoStatus.completed
          ? existingTodo.status == TodoStatus.completed
                ? existingTodo.actualCompletedAt
                : _clock()
          : null,
      clearActualCompletedAt: input.status != TodoStatus.completed,
      clearRecurrenceSeriesId: input.recurrenceRule == null,
    );
    await _update(id, updatedTodo);
    if (existingTodo.status != TodoStatus.completed &&
        updatedTodo.status == TodoStatus.completed) {
      await _createNextRecurringOccurrence(updatedTodo);
    }
  });

  Future<void> changeStatus(String id, TodoStatus status) =>
      _runAtomicTaskOperation('Change task status', () async {
        final todo = _findTodo(id);
        if (todo.status == status) return;
        _validateTransition(todo.status, status);
        final completedAt = status == TodoStatus.completed ? _clock() : null;
        await _update(
          id,
          todo.copyWith(
            status: status,
            actualCompletedAt: completedAt,
            clearActualCompletedAt: completedAt == null,
            lastModified: _clock(),
          ),
        );
        if (status == TodoStatus.completed) {
          await _createNextRecurringOccurrence(_findTodo(id));
        }
      });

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

  Future<TaskReminder> addReminder(
    String taskId, {
    required ReminderKind kind,
    required ReminderAnchor anchor,
    Duration offset = Duration.zero,
    bool isEnabled = true,
  }) async {
    final todo = _findTodo(taskId);
    final reminder = TaskReminder(
      id: _newReminderId(),
      kind: kind,
      anchor: anchor,
      offset: offset,
      isEnabled: isEnabled,
    );
    await _update(
      taskId,
      todo.copyWith(
        reminders: [...todo.reminders, reminder],
        lastModified: _clock(),
      ),
    );
    return reminder;
  }

  Future<void> updateReminder(
    String taskId,
    String reminderId,
    TaskReminder updatedReminder,
  ) async {
    final todo = _findTodo(taskId);
    final index = todo.reminders.indexWhere(
      (reminder) => reminder.id == reminderId,
    );
    if (index == -1) throw TodoNotFoundException(reminderId);
    if (updatedReminder.id != reminderId) {
      throw ArgumentError('Reminder ID cannot be changed.');
    }
    final reminders = [...todo.reminders]..[index] = updatedReminder;
    await _update(
      taskId,
      todo.copyWith(reminders: reminders, lastModified: _clock()),
    );
  }

  Future<void> setReminderEnabled(
    String taskId,
    String reminderId,
    bool enabled,
  ) async {
    final todo = _findTodo(taskId);
    final index = todo.reminders.indexWhere(
      (reminder) => reminder.id == reminderId,
    );
    if (index == -1) throw TodoNotFoundException(reminderId);
    final reminders = [...todo.reminders];
    reminders[index] = reminders[index].copyWith(isEnabled: enabled);
    await _update(
      taskId,
      todo.copyWith(reminders: reminders, lastModified: _clock()),
    );
  }

  Future<void> deleteReminder(String taskId, String reminderId) async {
    final todo = _findTodo(taskId);
    if (!todo.reminders.any((reminder) => reminder.id == reminderId)) {
      throw TodoNotFoundException(reminderId);
    }
    await _update(
      taskId,
      todo.copyWith(
        reminders: todo.reminders
            .where((reminder) => reminder.id != reminderId)
            .toList(),
        lastModified: _clock(),
      ),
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

  Future<void> setArchived(String id, bool value) async {
    final todo = _findTodo(id);
    await _update(id, todo.copyWith(isArchived: value, lastModified: _clock()));
  }

  Future<void> assignMatrixQuadrant(
    String id,
    EisenhowerQuadrant? quadrant,
  ) async {
    final todo = _findTodo(id);
    await _update(
      id,
      todo.copyWith(
        matrixQuadrant: quadrant,
        clearMatrixQuadrant: quadrant == null,
        lastModified: _clock(),
      ),
    );
  }

  Future<void> quickReschedule(String id, DateTime? dueDate) async {
    final todo = _findTodo(id);
    await _update(
      id,
      todo.copyWith(
        dueDate: dueDate,
        clearDueDate: dueDate == null,
        clearDueTime: dueDate == null,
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
    final before = _captureSnapshot();
    final todo = _findTodo(id);
    await _repository.deleteTodo(id);
    _todos = _todos.where((task) => task.id != id).toList();
    _deletedTodos.add(todo);
    _deletedAt[id] = _clock();
    _recordTaskOperation('Move task to trash', before);
    _recordActivity(todo, TaskActivityType.movedToTrash);
    notifyListeners();
  }

  Future<Todo?> undoDeletion({String? id}) async {
    if (_deletedTodos.isEmpty) {
      return null;
    }
    final todo = id == null
        ? _deletedTodos.last
        : _deletedTodos.where((item) => item.id == id).firstOrNull;
    if (todo == null) return null;
    if (_undoStack.isNotEmpty &&
        _undoStack.last.label == 'Move task to trash' &&
        _undoStack.last.before.active.any((item) => item.id == todo.id) &&
        _undoStack.last.after.trashed.any((item) => item.id == todo.id)) {
      await undo();
      return todo;
    }
    return restoreDeletedTask(todo.id);
  }

  Future<Todo> restoreDeletedTask(String id) async {
    final before = _captureSnapshot();
    final index = _deletedTodos.indexWhere((todo) => todo.id == id);
    if (index == -1) {
      throw TodoNotFoundException(id);
    }
    final todo = _deletedTodos[index];
    await _repository.addTodo(todo);
    _deletedTodos.removeAt(index);
    _deletedAt.remove(id);
    _todos = [..._todos, todo];
    _recordTaskOperation('Restore task from trash', before);
    _recordActivity(todo, TaskActivityType.restoredFromTrash);
    notifyListeners();
    return todo;
  }

  Future<void> undo() async {
    if (_undoStack.isEmpty) return;
    final operation = _undoStack.last;
    await _applySnapshot(operation.before);
    _undoStack.removeLast();
    _redoStack.add(operation);
    notifyListeners();
  }

  Future<void> redo() async {
    if (_redoStack.isEmpty) return;
    final operation = _redoStack.last;
    await _applySnapshot(operation.after);
    _redoStack.removeLast();
    _undoStack.add(operation);
    notifyListeners();
  }

  Future<void> restoreArchivedTask(String id) => setArchived(id, false);

  Future<void> permanentlyDeleteTask(String id) async {
    final trashedIndex = _deletedTodos.indexWhere((todo) => todo.id == id);
    if (trashedIndex != -1) {
      final deleted = _deletedTodos.removeAt(trashedIndex);
      _deletedAt.remove(id);
      _clearOperationHistory();
      _recordActivity(deleted, TaskActivityType.permanentlyDeleted);
      notifyListeners();
      return;
    }

    final todo = _findTodo(id);
    if (!todo.isArchived) {
      throw ArgumentError(
        'Only archived or trashed tasks can be deleted permanently.',
      );
    }
    await _repository.deleteTodo(id);
    _todos = _todos.where((task) => task.id != id).toList();
    _clearOperationHistory();
    _recordActivity(todo, TaskActivityType.permanentlyDeleted);
    notifyListeners();
  }

  Future<void> emptyTrash() async {
    if (_deletedTodos.isEmpty) return;
    for (final todo in List<Todo>.of(_deletedTodos)) {
      _recordActivity(todo, TaskActivityType.permanentlyDeleted);
    }
    _deletedTodos.clear();
    _deletedAt.clear();
    _clearOperationHistory();
    notifyListeners();
  }

  Future<void> bulkComplete(Iterable<String> ids) =>
      _runBulkOperation('Complete selected tasks', () async {
        for (final id in _uniqueIds(ids)) {
          await setCompleted(id, true);
        }
      });

  Future<void> bulkDelete(Iterable<String> ids) =>
      _runBulkOperation('Move selected tasks to trash', () async {
        for (final id in _uniqueIds(ids)) {
          await deleteTodo(id);
        }
      });

  Future<void> bulkArchive(Iterable<String> ids) =>
      _runBulkOperation('Archive selected tasks', () async {
        for (final id in _uniqueIds(ids)) {
          await setArchived(id, true);
        }
      });

  Future<void> bulkChangePriority(
    Iterable<String> ids,
    TodoPriority priority,
  ) => _runBulkOperation('Change selected task priority', () async {
    for (final id in _uniqueIds(ids)) {
      await changePriority(id, priority);
    }
  });

  Future<void> bulkChangeCategory(Iterable<String> ids, String categoryId) =>
      _runBulkOperation('Change selected task category', () async {
        final category = _categories
            .where((item) => item.id == categoryId)
            .firstOrNull;
        if (category == null) throw TodoNotFoundException(categoryId);
        for (final id in _uniqueIds(ids)) {
          final todo = _findTodo(id);
          await _update(
            id,
            todo.copyWith(
              categoryId: category.id,
              category: _legacyCategory(category.id, todo.category),
              lastModified: _clock(),
            ),
          );
        }
      });

  Future<void> bulkAssignProject(Iterable<String> ids, String? projectId) =>
      _runBulkOperation('Assign selected tasks to project', () async {
        if (projectId != null &&
            !_projects.any((project) => project.id == projectId)) {
          throw TodoNotFoundException(projectId);
        }
        for (final id in _uniqueIds(ids)) {
          final todo = _findTodo(id);
          await _update(
            id,
            todo.copyWith(
              projectId: projectId,
              clearProject: projectId == null,
              lastModified: _clock(),
            ),
          );
        }
      });

  Future<void> bulkAddTags(
    Iterable<String> ids,
    Iterable<String> tagNames,
  ) => _runBulkOperation('Add tags to selected tasks', () async {
    final taskIds = _uniqueIds(ids);
    final names = tagNames
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toSet()
        .toList();
    if (names.isEmpty) throw ArgumentError('Choose at least one tag.');
    for (final name in names) {
      _ensureUniqueName(
        name,
        _tags
            .where((tag) => tag.name.toLowerCase() != name.toLowerCase())
            .map((tag) => tag.name),
        'tag',
      );
    }
    final tags = names.map(_findOrCreateTag).toList();
    for (final id in taskIds) {
      final todo = _findTodo(id);
      final tagIds = {...todo.tagIds, ...tags.map((tag) => tag.id)}.toList();
      final taskTags = {...todo.tags, ...tags.map((tag) => tag.name)}.toList();
      await _update(
        id,
        todo.copyWith(tagIds: tagIds, tags: taskTags, lastModified: _clock()),
      );
    }
  });

  Todo _createTodo(TodoInput input) {
    final now = _clock();
    final todo = _fromInput(_newId(), input, lastModified: now);
    return todo.status == TodoStatus.completed
        ? todo.copyWith(actualCompletedAt: now)
        : todo;
  }

  Todo _fromInput(
    String id,
    TodoInput input, {
    required DateTime lastModified,
  }) {
    if (input.projectId != null &&
        !_projects.any((project) => project.id == input.projectId)) {
      throw TodoNotFoundException(input.projectId!);
    }
    final categoryId = input.categoryId ?? input.category.name;
    if (!_categories.any((category) => category.id == categoryId)) {
      throw TodoNotFoundException(categoryId);
    }
    if (input.recurrenceRule != null &&
        input.startDate == null &&
        input.dueDate == null) {
      throw ArgumentError(
        'A recurring task must have a start date or due date.',
      );
    }
    final assignedTags = input.tagIds.isNotEmpty
        ? input.tagIds.map((id) {
            final tag = _tagById(id);
            if (tag == null) throw TodoNotFoundException(id);
            return tag;
          }).toList()
        : input.tags.map(_findOrCreateTag).toList();
    final recurrenceRule = _anchorRecurrenceRule(
      input.recurrenceRule,
      input.startDate ?? input.dueDate,
    );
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
      dueTime: input.dueTime,
      endTime: input.endTime,
      estimatedDuration: input.estimatedDuration,
      isAllDay: input.isAllDay,
      recurrenceRule: recurrenceRule,
      recurrenceSeriesId:
          input.recurrenceSeriesId ?? (recurrenceRule == null ? null : id),
      occurrenceIndex: input.occurrenceIndex,
      reminders: input.reminders,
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

  String _newReminderId() => _newManagementId('reminder');

  RecurrenceRule? _anchorRecurrenceRule(
    RecurrenceRule? rule,
    DateTime? initialDate,
  ) {
    if (rule == null || initialDate == null || rule.anchorDay != null) {
      return rule;
    }
    return rule.copyWith(
      anchorMonth: initialDate.month,
      anchorDay: initialDate.day,
    );
  }

  Future<void> _createNextRecurringOccurrence(Todo completedTodo) async {
    final rule = completedTodo.recurrenceRule;
    final currentDate = completedTodo.startDate ?? completedTodo.dueDate;
    final seriesId = completedTodo.recurrenceSeriesId;
    if (rule == null || currentDate == null || seriesId == null) return;

    final nextIndex = completedTodo.occurrenceIndex + 1;
    if (!_schedulingService.canGenerateOccurrence(
      rule: rule,
      nextOccurrenceIndex: nextIndex,
    )) {
      return;
    }
    final occurrenceKey = '$seriesId:$nextIndex';
    if (!_creatingOccurrenceKeys.add(occurrenceKey)) return;
    try {
      if (_todos.any(
            (todo) =>
                todo.recurrenceSeriesId == seriesId &&
                todo.occurrenceIndex == nextIndex,
          ) ||
          _deletedTodos.any(
            (todo) =>
                todo.recurrenceSeriesId == seriesId &&
                todo.occurrenceIndex == nextIndex,
          )) {
        return;
      }
      final nextDate = _schedulingService.nextOccurrence(currentDate, rule);
      if (nextDate == null) return;

      final hasStartDate = completedTodo.startDate != null;
      final dueOffset = hasStartDate && completedTodo.dueDate != null
          ? _schedulingService.calendarDayDifference(
              completedTodo.startDate!,
              completedTodo.dueDate!,
            )
          : 0;
      final nextDueDate = completedTodo.dueDate == null
          ? null
          : hasStartDate
          ? _schedulingService.addCalendarDays(nextDate, dueOffset)
          : nextDate;
      final reminders = completedTodo.reminders
          .map(
            (reminder) => TaskReminder(
              id: _newReminderId(),
              kind: reminder.kind,
              anchor: reminder.anchor,
              offset: reminder.offset,
              isEnabled: reminder.isEnabled,
            ),
          )
          .toList();
      final input = TodoInput.fromTodo(completedTodo).copyWith(
        status: TodoStatus.notStarted,
        startDate: hasStartDate ? nextDate : null,
        clearStartDate: !hasStartDate,
        dueDate: nextDueDate,
        clearDueDate: nextDueDate == null,
        recurrenceSeriesId: seriesId,
        occurrenceIndex: nextIndex,
        reminders: reminders,
      );
      final nextTodo = _createTodo(input);
      final before = _captureSnapshot();
      await _repository.addTodo(nextTodo);
      _todos = [..._todos, nextTodo];
      _recordTaskOperation('Create recurring task occurrence', before);
      _recordActivity(nextTodo, TaskActivityType.created);
      notifyListeners();
    } finally {
      _creatingOccurrenceKeys.remove(occurrenceKey);
    }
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
    final before = _captureSnapshot();
    final previousTodo = _todos[index];
    await _repository.updateTodo(updatedTodo);
    _todos = [..._todos]..[index] = updatedTodo;
    _recordTaskOperation('Edit task', before);
    _recordActivityChanges(previousTodo, updatedTodo);
    notifyListeners();
  }

  Future<void> _persistTaskUpdatesAtomically(List<Todo> updatedTodos) async {
    final originals = {
      for (final updated in updatedTodos)
        updated.id: _todos.firstWhere((todo) => todo.id == updated.id),
    };
    final persistedIds = <String>[];
    try {
      for (final updated in updatedTodos) {
        await _repository.updateTodo(updated);
        persistedIds.add(updated.id);
      }
    } catch (_) {
      for (final id in persistedIds.reversed) {
        await _repository.updateTodo(originals[id]!);
      }
      rethrow;
    }
  }

  _TaskSnapshot _captureSnapshot() => _TaskSnapshot(
    active: _todos,
    trashed: _deletedTodos,
    deletedAt: _deletedAt,
  );

  void _recordTaskOperation(String label, _TaskSnapshot before) {
    if (_batchSnapshot != null) return;
    _undoStack.add(
      _TaskOperation(label: label, before: before, after: _captureSnapshot()),
    );
    if (_undoStack.length > _maxOperationHistory) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
  }

  void _clearOperationHistory() {
    _undoStack.clear();
    _redoStack.clear();
  }

  Future<T> _runAtomicTaskOperation<T>(
    String label,
    Future<T> Function() action,
  ) async {
    if (_batchSnapshot != null) {
      return action();
    }
    final before = _captureSnapshot();
    final tagsBefore = List<TodoTag>.of(_tags);
    final eventCount = _activityHistory.length;
    _batchSnapshot = before;
    try {
      final result = await action();
      final after = _captureSnapshot();
      _batchSnapshot = null;
      _trimActivityHistory();
      if (!_snapshotMatches(before, after)) _recordTaskOperation(label, before);
      return result;
    } catch (_) {
      _batchSnapshot = null;
      _activityHistory.removeRange(eventCount, _activityHistory.length);
      await _applySnapshot(before);
      _tags
        ..clear()
        ..addAll(tagsBefore);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _runBulkOperation(
    String label,
    Future<void> Function() action,
  ) async {
    if (_batchSnapshot != null) {
      throw StateError('Task operations cannot be nested.');
    }
    final before = _captureSnapshot();
    final tagsBefore = List<TodoTag>.of(_tags);
    final eventCount = _activityHistory.length;
    _batchSnapshot = before;
    try {
      await action();
      final after = _captureSnapshot();
      _batchSnapshot = null;
      _trimActivityHistory();
      if (!_snapshotMatches(before, after)) _recordTaskOperation(label, before);
    } catch (_) {
      _batchSnapshot = null;
      _activityHistory.removeRange(eventCount, _activityHistory.length);
      await _applySnapshot(before);
      _tags
        ..clear()
        ..addAll(tagsBefore);
      notifyListeners();
      rethrow;
    }
  }

  bool _snapshotMatches(_TaskSnapshot first, _TaskSnapshot second) =>
      first.active.length == second.active.length &&
      first.trashed.length == second.trashed.length &&
      first.active.asMap().entries.every(
        (entry) => identical(entry.value, second.active[entry.key]),
      ) &&
      first.trashed.asMap().entries.every(
        (entry) => identical(entry.value, second.trashed[entry.key]),
      ) &&
      first.deletedAt.length == second.deletedAt.length &&
      first.deletedAt.entries.every(
        (entry) => second.deletedAt[entry.key] == entry.value,
      );

  Future<void> _applySnapshot(_TaskSnapshot snapshot) async {
    final currentById = {for (final todo in _todos) todo.id: todo};
    final targetById = {for (final todo in snapshot.active) todo.id: todo};
    for (final id in currentById.keys.where(
      (id) => !targetById.containsKey(id),
    )) {
      await _repository.deleteTodo(id);
    }
    for (final todo in snapshot.active) {
      if (currentById.containsKey(todo.id)) {
        if (!identical(currentById[todo.id], todo)) {
          await _repository.updateTodo(todo);
        }
      } else {
        await _repository.addTodo(todo);
      }
    }
    _todos = List<Todo>.of(snapshot.active);
    _deletedTodos
      ..clear()
      ..addAll(snapshot.trashed);
    _deletedAt
      ..clear()
      ..addAll(snapshot.deletedAt);
  }

  List<String> _uniqueIds(Iterable<String> ids) {
    final result = ids.toSet().toList();
    if (result.isEmpty) throw ArgumentError('Select at least one task.');
    for (final id in result) {
      _findTodo(id);
    }
    return result;
  }

  void _recordActivity(Todo todo, TaskActivityType type, [String? details]) {
    _activityHistory.add(
      TaskActivityEvent(
        taskId: todo.id,
        taskTitle: todo.title,
        type: type,
        occurredAt: _clock(),
        details: details,
      ),
    );
    if (_batchSnapshot == null) _trimActivityHistory();
  }

  void _trimActivityHistory() {
    if (_activityHistory.length > 500) {
      _activityHistory.removeRange(0, _activityHistory.length - 500);
    }
  }

  void _recordActivityChanges(Todo oldTodo, Todo newTodo) {
    if (oldTodo.priority != newTodo.priority) {
      _recordActivity(
        newTodo,
        TaskActivityType.priorityChanged,
        '${oldTodo.priority.label} → ${newTodo.priority.label}',
      );
    }
    if (oldTodo.dueDate != newTodo.dueDate) {
      _recordActivity(
        newTodo,
        TaskActivityType.dueDateChanged,
        newTodo.dueDate?.toIso8601String().split('T').first ?? 'No due date',
      );
    }
    if (oldTodo.status != newTodo.status) {
      if (newTodo.status == TodoStatus.completed) {
        _recordActivity(newTodo, TaskActivityType.completed);
      } else if (oldTodo.status == TodoStatus.completed) {
        _recordActivity(newTodo, TaskActivityType.reopened);
      }
    }
    if (oldTodo.isArchived != newTodo.isArchived) {
      _recordActivity(
        newTodo,
        newTodo.isArchived
            ? TaskActivityType.archived
            : TaskActivityType.unarchived,
      );
    }
    final wasEdited =
        oldTodo.title != newTodo.title ||
        oldTodo.description != newTodo.description ||
        oldTodo.status != newTodo.status ||
        oldTodo.priority != newTodo.priority ||
        oldTodo.categoryId != newTodo.categoryId ||
        oldTodo.startDate != newTodo.startDate ||
        oldTodo.dueDate != newTodo.dueDate ||
        oldTodo.startTime != newTodo.startTime ||
        oldTodo.dueTime != newTodo.dueTime ||
        oldTodo.endTime != newTodo.endTime ||
        oldTodo.estimatedDuration != newTodo.estimatedDuration ||
        oldTodo.isAllDay != newTodo.isAllDay ||
        oldTodo.projectId != newTodo.projectId ||
        oldTodo.notes != newTodo.notes ||
        oldTodo.actualCompletedAt != newTodo.actualCompletedAt ||
        !identical(oldTodo.recurrenceRule, newTodo.recurrenceRule) ||
        oldTodo.recurrenceSeriesId != newTodo.recurrenceSeriesId ||
        oldTodo.occurrenceIndex != newTodo.occurrenceIndex ||
        oldTodo.isImportant != newTodo.isImportant ||
        oldTodo.isFavourite != newTodo.isFavourite ||
        oldTodo.isPinned != newTodo.isPinned ||
        oldTodo.isArchived != newTodo.isArchived ||
        oldTodo.matrixQuadrant != newTodo.matrixQuadrant ||
        oldTodo.tags.join('\u0000') != newTodo.tags.join('\u0000') ||
        oldTodo.tagIds.join('\u0000') != newTodo.tagIds.join('\u0000') ||
        !_sameReferences(oldTodo.reminders, newTodo.reminders) ||
        !_sameReferences(oldTodo.subtasks, newTodo.subtasks);
    if (wasEdited) _recordActivity(newTodo, TaskActivityType.edited);
  }

  bool _sameReferences<T>(List<T> first, List<T> second) =>
      first.length == second.length &&
      first.asMap().entries.every(
        (entry) => identical(entry.value, second[entry.key]),
      );

  void _validateTransition(TodoStatus from, TodoStatus to) {
    if (!from.canTransitionTo(to)) {
      throw InvalidTodoTransitionException(from.label, to.label);
    }
  }
}

class _TaskSnapshot {
  _TaskSnapshot({
    required Iterable<Todo> active,
    required Iterable<Todo> trashed,
    required Map<String, DateTime> deletedAt,
  }) : active = List<Todo>.unmodifiable(active),
       trashed = List<Todo>.unmodifiable(trashed),
       deletedAt = Map<String, DateTime>.unmodifiable(deletedAt);

  final List<Todo> active;
  final List<Todo> trashed;
  final Map<String, DateTime> deletedAt;
}

class _TaskOperation {
  const _TaskOperation({
    required this.label,
    required this.before,
    required this.after,
  });

  final String label;
  final _TaskSnapshot before;
  final _TaskSnapshot after;
}
