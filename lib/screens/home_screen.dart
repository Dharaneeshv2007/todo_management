import 'dart:async';

import 'package:flutter/material.dart';

import '../controllers/todo_controller.dart';
import '../models/todo.dart';
import '../models/calendar_view.dart';
import '../models/todo_filter_option.dart';
import '../models/todo_input.dart';
import '../models/task_category.dart';
import '../repositories/todo_repository.dart';
import '../widgets/empty_state.dart';
import '../widgets/todo_card.dart';
import '../widgets/todo_filter.dart';
import '../widgets/todo_search.dart';
import '../widgets/todo_sort.dart';
import '../widgets/todo_stats.dart';
import '../widgets/task_metadata_icon.dart';
import 'add_todo_screen.dart';
import 'edit_todo_screen.dart';
import 'task_management_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.controller});

  final TodoController controller;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();

  TodoController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _addTodo() async {
    final input = await Navigator.push<TodoInput>(
      context,
      MaterialPageRoute(
        builder: (context) => AddTodoScreen(controller: _controller),
      ),
    );
    if (input == null || !mounted) {
      return;
    }
    await _runMutation(() async {
      await _controller.addTodo(input);
    });
  }

  Future<void> _quickAddTodo() async {
    final titleController = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Quick task'),
        content: TextField(
          controller: titleController,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Task title'),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.pop(context, value);
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (titleController.text.trim().isNotEmpty) {
                Navigator.pop(context, titleController.text);
              }
            },
            child: const Text('Add task'),
          ),
        ],
      ),
    );
    titleController.dispose();
    if (title != null && mounted) {
      await _runMutation(() async {
        await _controller.createQuickTask(title);
      });
    }
  }

  Future<void> _editTodo(Todo todo) async {
    final input = await Navigator.push<TodoInput>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            EditTodoScreen(todo: todo, controller: _controller),
      ),
    );
    if (input == null || !mounted) {
      return;
    }
    await _runMutation(() => _controller.updateTodo(todo.id, input));
  }

  Future<void> _runMutation(Future<void> Function() mutation) async {
    try {
      await mutation();
    } on TodoRepositoryException catch (error) {
      _showMessage(error.message);
    } on ArgumentError catch (error) {
      _showMessage(error.message?.toString() ?? 'Invalid task operation.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmDelete(Todo todo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete task?'),
        content: Text('"${todo.title}" will move to recently deleted tasks.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await _runMutation(() => _controller.deleteTodo(todo.id));
    if (!mounted ||
        !_controller.deletedTodos.any((item) => item.id == todo.id)) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Task deleted'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => _runMutation(() async {
            await _controller.undoDeletion();
          }),
        ),
      ),
    );
  }

  Future<void> _handleTaskAction(Todo todo, TodoCardAction action) async {
    switch (action) {
      case TodoCardAction.duplicate:
        await _runMutation(() async {
          await _controller.duplicateTask(todo.id);
        });
      case TodoCardAction.reschedule:
        final now = DateTime.now();
        final dueDate = await showDatePicker(
          context: context,
          initialDate: todo.dueDate ?? now,
          firstDate: DateTime(1900),
          lastDate: DateTime(2100),
        );
        if (dueDate != null && mounted) {
          await _runMutation(
            () => _controller.quickReschedule(todo.id, dueDate),
          );
        }
      case TodoCardAction.addNote:
        await _addNote(todo);
      case TodoCardAction.important:
        await _runMutation(
          () => _controller.setImportant(todo.id, !todo.isImportant),
        );
      case TodoCardAction.favourite:
        await _runMutation(
          () => _controller.setFavourite(todo.id, !todo.isFavourite),
        );
      case TodoCardAction.pin:
        await _runMutation(
          () => _controller.setPinned(todo.id, !todo.isPinned),
        );
      case TodoCardAction.delete:
        await _confirmDelete(todo);
    }
  }

  Future<void> _addNote(Todo todo) async {
    final noteController = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add task note'),
        content: TextField(
          controller: noteController,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(hintText: 'Write a note'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, noteController.text),
            child: const Text('Add note'),
          ),
        ],
      ),
    );
    noteController.dispose();
    if (note != null && mounted) {
      await _runMutation(() => _controller.addNote(todo.id, note));
    }
  }

  Future<void> _restoreTask(String id) async {
    await _runMutation(() async {
      await _controller.restoreDeletedTask(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final todos = _controller.todos;
        final visibleTodos = _controller.displayedTodos;
        final hasSearch = _controller.searchQuery.trim().isNotEmpty;

        return Scaffold(
          appBar: AppBar(
            title: const Text('My Todos'),
            actions: [
              IconButton(
                tooltip: 'Manage projects, categories and tags',
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        TaskManagementScreen(controller: _controller),
                  ),
                ),
                icon: const Icon(Icons.dashboard_customize_outlined),
              ),
              IconButton(
                tooltip: 'Quick task',
                onPressed: _quickAddTodo,
                icon: const Icon(Icons.flash_on),
              ),
            ],
          ),
          body: Column(
            children: [
              TodoStats(todos: todos),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    ...CalendarView.values.map(
                      (view) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(view.label),
                          selected: _controller.calendarView == view,
                          onSelected: (_) => _controller.setCalendarView(view),
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 12),
                    FilterChip(
                      label: const Text('Project: All'),
                      selected: _controller.projectFilterId == null,
                      onSelected: (_) => _controller.setProjectFilter(null),
                    ),
                    ..._controller.activeProjects.map(
                      (project) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: FilterChip(
                          avatar: Icon(
                            taskMetadataIcon(project.iconCodePoint),
                            color: Color(project.colorValue),
                          ),
                          label: Text(
                            'Project: ${project.name} (${project.taskCount(todos)})',
                          ),
                          selected: _controller.projectFilterId == project.id,
                          onSelected: (_) => _controller.setProjectFilter(
                            _controller.projectFilterId == project.id
                                ? null
                                : project.id,
                          ),
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 12),
                    FilterChip(
                      label: const Text('Category: All'),
                      selected: _controller.categoryFilterId == null,
                      onSelected: (_) => _controller.setCategoryFilter(null),
                    ),
                    ..._controller.categories.map(
                      (TaskCategory category) => Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: FilterChip(
                          avatar: Icon(
                            taskMetadataIcon(category.iconCodePoint),
                            color: Color(category.colorValue),
                          ),
                          label: Text('Category: ${category.name}'),
                          selected: _controller.categoryFilterId == category.id,
                          onSelected: (_) => _controller.setCategoryFilter(
                            _controller.categoryFilterId == category.id
                                ? null
                                : category.id,
                          ),
                        ),
                      ),
                    ),
                    if (_controller.tags.isNotEmpty) ...[
                      const VerticalDivider(width: 12),
                      FilterChip(
                        label: const Text('Tag: All'),
                        selected: _controller.tagFilterId == null,
                        onSelected: (_) => _controller.setTagFilter(null),
                      ),
                      ..._controller.tags.map(
                        (tag) => Padding(
                          padding: const EdgeInsets.only(left: 6),
                          child: FilterChip(
                            label: Text(
                              '#${tag.name} (${_controller.taskCountForTag(tag.id)})',
                            ),
                            selected: _controller.tagFilterId == tag.id,
                            onSelected: (_) => _controller.setTagFilter(
                              _controller.tagFilterId == tag.id ? null : tag.id,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  children: [
                    _TaskViewChip(
                      label: 'Overdue',
                      count: _controller.overdueTodos.length,
                      selected: _controller.filter == TodoFilterOption.overdue,
                      onTap: () => _controller.setFilter(
                        _controller.filter == TodoFilterOption.overdue
                            ? TodoFilterOption.all
                            : TodoFilterOption.overdue,
                      ),
                    ),
                    _TaskViewChip(
                      label: 'Due today',
                      count: _controller.dueTodayTodos.length,
                      selected: _controller.filter == TodoFilterOption.dueToday,
                      onTap: () => _controller.setFilter(
                        _controller.filter == TodoFilterOption.dueToday
                            ? TodoFilterOption.all
                            : TodoFilterOption.dueToday,
                      ),
                    ),
                    _TaskViewChip(
                      label: 'Upcoming',
                      count: _controller.upcomingTodos.length,
                      selected: _controller.filter == TodoFilterOption.upcoming,
                      onTap: () => _controller.setFilter(
                        _controller.filter == TodoFilterOption.upcoming
                            ? TodoFilterOption.all
                            : TodoFilterOption.upcoming,
                      ),
                    ),
                    _TaskViewChip(
                      label: 'Recently modified',
                      count: _controller.recentlyModifiedTodos.length,
                      selected:
                          _controller.filter ==
                          TodoFilterOption.recentlyModified,
                      onTap: () => _controller.setFilter(
                        _controller.filter == TodoFilterOption.recentlyModified
                            ? TodoFilterOption.all
                            : TodoFilterOption.recentlyModified,
                      ),
                    ),
                  ],
                ),
              ),
              TodoSearch(
                controller: _searchController,
                onChanged: _controller.setSearchQuery,
              ),
              TodoFilter(
                selectedFilter: _controller.filter,
                onFilterChanged: _controller.setFilter,
              ),
              TodoSort(
                selectedSort: _controller.sort,
                onSortChanged: _controller.setSort,
              ),
              const Divider(),
              if (_controller.loadError != null)
                MaterialBanner(
                  content: Text(_controller.loadError!),
                  actions: [
                    TextButton(
                      onPressed: () => unawaited(_controller.load()),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              Expanded(
                child: _controller.isLoading && todos.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : visibleTodos.isEmpty && _controller.deletedTodos.isEmpty
                    ? EmptyState(
                        title: hasSearch
                            ? 'No Matching Todos'
                            : _controller.filter == TodoFilterOption.all
                            ? 'No Todos Yet'
                            : 'No Todos Found',
                        message: hasSearch
                            ? 'Try a different search.'
                            : 'Add a new todo to get started.',
                      )
                    : ListView(
                        children: [
                          if (visibleTodos.isEmpty)
                            const SizedBox(
                              height: 220,
                              child: EmptyState(
                                title: 'No matching tasks',
                                message: 'Try a different search or filter.',
                              ),
                            ),
                          ...visibleTodos.map(
                            (todo) => TodoCard(
                              todo: todo,
                              categoryInfo: _controller.categories
                                  .where(
                                    (category) =>
                                        category.id ==
                                        (todo.categoryId ?? todo.category.name),
                                  )
                                  .firstOrNull,
                              projectInfo: _controller.projects
                                  .where(
                                    (project) => project.id == todo.projectId,
                                  )
                                  .firstOrNull,
                              onTap: () => _editTodo(todo),
                              onDelete: () => _confirmDelete(todo),
                              onAction: (action) =>
                                  _handleTaskAction(todo, action),
                              onPriorityChanged: (priority) => _runMutation(
                                () => _controller.changePriority(
                                  todo.id,
                                  priority,
                                ),
                              ),
                              onCompleted: (value) {
                                if (value != null) {
                                  _runMutation(
                                    () => _controller.setCompleted(
                                      todo.id,
                                      value,
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                          if (_controller.deletedTodos.isNotEmpty)
                            ExpansionTile(
                              title: Text(
                                'Recently deleted (${_controller.deletedTodos.length})',
                              ),
                              children: _controller.deletedTodos
                                  .map(
                                    (todo) => ListTile(
                                      leading: const Icon(Icons.delete_outline),
                                      title: Text(todo.title),
                                      trailing: TextButton(
                                        onPressed: () => _restoreTask(todo.id),
                                        child: const Text('Restore'),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                        ],
                      ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: _addTodo,
            child: const Icon(Icons.add),
          ),
          floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        );
      },
    );
  }
}

class _TaskViewChip extends StatelessWidget {
  const _TaskViewChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilterChip(
        label: Text('$label ($count)'),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}
