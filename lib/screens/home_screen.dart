import 'dart:async';

import 'package:flutter/material.dart';

import '../controllers/todo_controller.dart';
import '../controllers/productivity_controller.dart';
import '../models/todo.dart';
import '../models/calendar_view.dart';
import '../models/todo_filter_option.dart';
import '../models/todo_input.dart';
import '../models/todo_priority.dart';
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
import 'eisenhower_matrix_screen.dart';
import 'task_management_screen.dart';
import 'productivity_screen.dart';
import 'task_history_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.productivityController,
  });

  final TodoController controller;
  final ProductivityController productivityController;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selectedTaskIds = {};
  bool _selectionMode = false;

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
            await _controller.undoDeletion(id: todo.id);
          }),
        ),
      ),
    );
  }

  Future<void> _handleTaskAction(Todo todo, TodoCardAction action) async {
    switch (action) {
      case TodoCardAction.duplicate:
        await _duplicateTask(todo);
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
      case TodoCardAction.archive:
        await _runMutation(
          () => _controller.setArchived(todo.id, !todo.isArchived),
        );
      case TodoCardAction.delete:
        await _confirmDelete(todo);
    }
  }

  Future<void> _duplicateTask(Todo todo) async {
    var includeSubtasks = true;
    var copyReminders = true;
    var copyRecurrence = true;
    final options = await showDialog<(bool, bool, bool)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Duplicate task'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Include subtasks'),
                value: includeSubtasks,
                onChanged: (value) =>
                    setDialogState(() => includeSubtasks = value ?? false),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Copy reminders'),
                value: copyReminders,
                onChanged: (value) =>
                    setDialogState(() => copyReminders = value ?? false),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Copy recurrence settings'),
                value: copyRecurrence,
                onChanged: (value) =>
                    setDialogState(() => copyRecurrence = value ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, (
                includeSubtasks,
                copyReminders,
                copyRecurrence,
              )),
              child: const Text('Duplicate'),
            ),
          ],
        ),
      ),
    );
    if (options == null || !mounted) return;
    await _runMutation(() async {
      await _controller.duplicateTask(
        todo.id,
        includeSubtasks: options.$1,
        copyReminders: options.$2,
        copyRecurrence: options.$3,
      );
    });
  }

  Future<void> _runBulkAction(_BulkAction action) async {
    final ids = List<String>.of(_selectedTaskIds);
    if (ids.isEmpty) return;
    var cancelled = false;
    switch (action) {
      case _BulkAction.complete:
        await _runMutation(() => _controller.bulkComplete(ids));
      case _BulkAction.delete:
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Move selected tasks to trash?'),
            content: Text('${ids.length} task(s) will be moved to trash.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Move to trash'),
              ),
            ],
          ),
        );
        if (confirmed == true && mounted) {
          await _runMutation(() => _controller.bulkDelete(ids));
        } else {
          cancelled = true;
        }
      case _BulkAction.archive:
        await _runMutation(() => _controller.bulkArchive(ids));
      case _BulkAction.priority:
        final priority = await showDialog<TodoPriority>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Set priority'),
            children: TodoPriority.values
                .map(
                  (value) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, value),
                    child: Text(value.label),
                  ),
                )
                .toList(),
          ),
        );
        if (priority != null && mounted) {
          await _runMutation(
            () => _controller.bulkChangePriority(ids, priority),
          );
        } else {
          cancelled = true;
        }
      case _BulkAction.category:
        final categoryId = await showDialog<String>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Set category'),
            children: _controller.categories
                .map(
                  (category) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(context, category.id),
                    child: Text(category.name),
                  ),
                )
                .toList(),
          ),
        );
        if (categoryId != null && mounted) {
          await _runMutation(
            () => _controller.bulkChangeCategory(ids, categoryId),
          );
        } else {
          cancelled = true;
        }
      case _BulkAction.project:
        final projectId = await showDialog<String>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Assign project'),
            children: [
              SimpleDialogOption(
                onPressed: () => Navigator.pop(context, ''),
                child: const Text('No project'),
              ),
              ..._controller.activeProjects.map(
                (project) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, project.id),
                  child: Text(project.name),
                ),
              ),
            ],
          ),
        );
        if (projectId != null && mounted) {
          await _runMutation(
            () => _controller.bulkAssignProject(
              ids,
              projectId.isEmpty ? null : projectId,
            ),
          );
        } else {
          cancelled = true;
        }
      case _BulkAction.tags:
        final selectedTags = <String>{};
        final tagNames = await showDialog<List<String>>(
          context: context,
          builder: (context) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
              title: const Text('Add tags'),
              content: _controller.tags.isEmpty
                  ? const Text('Create tags in task management first.')
                  : SizedBox(
                      width: 360,
                      child: Wrap(
                        spacing: 6,
                        children: _controller.tags
                            .map(
                              (tag) => FilterChip(
                                label: Text(tag.name),
                                selected: selectedTags.contains(tag.name),
                                onSelected: (selected) {
                                  setDialogState(() {
                                    if (selected) {
                                      selectedTags.add(tag.name);
                                    } else {
                                      selectedTags.remove(tag.name);
                                    }
                                  });
                                },
                              ),
                            )
                            .toList(),
                      ),
                    ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: selectedTags.isEmpty
                      ? null
                      : () => Navigator.pop(context, selectedTags.toList()),
                  child: const Text('Add tags'),
                ),
              ],
            ),
          ),
        );
        if (tagNames != null && mounted) {
          await _runMutation(() => _controller.bulkAddTags(ids, tagNames));
        } else {
          cancelled = true;
        }
    }
    if (mounted && !cancelled) {
      setState(() => _selectedTaskIds.clear());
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

  Future<void> _showAdvancedFilters() async {
    final selected = Set<TodoFilterOption>.of(_controller.advancedFilters)
      ..remove(_controller.filter);
    final options = TodoFilterOption.values.where(
      (option) =>
          option != TodoFilterOption.all && option != _controller.filter,
    );
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Combine filters'),
          content: SizedBox(
            width: 420,
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: options
                    .map(
                      (option) => FilterChip(
                        label: Text(option.label),
                        selected: selected.contains(option),
                        onSelected: (enabled) {
                          setDialogState(() {
                            if (enabled) {
                              selected.add(option);
                            } else {
                              selected.remove(option);
                            }
                          });
                          _controller.setAdvancedFilters(selected);
                        },
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                selected.clear();
                _controller.setAdvancedFilters(selected);
                setDialogState(() {});
              },
              child: const Text('Clear custom filters'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _manageSavedFilters() async {
    final nameController = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Saved filter configurations'),
          content: SizedBox(
            width: 440,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Configuration name',
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Save current filters',
                      icon: const Icon(Icons.save_outlined),
                      onPressed: () {
                        try {
                          _controller.saveCurrentFilter(nameController.text);
                          nameController.clear();
                          setDialogState(() {});
                        } on ArgumentError catch (error) {
                          _showMessage(
                            error.message?.toString() ??
                                'Could not save this filter.',
                          );
                        }
                      },
                    ),
                  ],
                ),
                const Divider(),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: _controller.savedFilters
                        .map(
                          (saved) => ListTile(
                            title: Text(saved.name),
                            subtitle: Text(
                              '${saved.configuration.filter.label} · '
                              '${saved.configuration.sort.label}',
                            ),
                            onTap: () {
                              _controller.applySavedFilter(saved.id);
                              Navigator.pop(context);
                            },
                            trailing: IconButton(
                              tooltip: 'Delete saved filter',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () {
                                _controller.deleteSavedFilter(saved.id);
                                setDialogState(() {});
                              },
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
  }

  Future<void> _openMatrix() => Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder: (context) => EisenhowerMatrixScreen(controller: _controller),
    ),
  );

  void _handleAppAction(_AppAction action) {
    switch (action) {
      case _AppAction.history:
        Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (context) => TaskHistoryScreen(controller: _controller),
          ),
        );
      case _AppAction.quickTask:
        _quickAddTodo();
      case _AppAction.matrix:
        _openMatrix();
      case _AppAction.productivity:
        Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (context) => ProductivityScreen(
              todoController: _controller,
              productivityController: widget.productivityController,
            ),
          ),
        );
    }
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
            title: Text(
              _selectionMode && _selectedTaskIds.isNotEmpty
                  ? 'My Todos (${_selectedTaskIds.length} selected)'
                  : 'My Todos',
            ),
            actions: [
              IconButton(
                tooltip: _controller.canUndo
                    ? 'Undo last task operation'
                    : 'Nothing to undo',
                onPressed: _controller.canUndo
                    ? () => _runMutation(_controller.undo)
                    : null,
                icon: const Icon(Icons.undo),
              ),
              IconButton(
                tooltip: _controller.canRedo
                    ? 'Redo task operation'
                    : 'Nothing to redo',
                onPressed: _controller.canRedo
                    ? () => _runMutation(_controller.redo)
                    : null,
                icon: const Icon(Icons.redo),
              ),
              if (_selectedTaskIds.isNotEmpty)
                PopupMenuButton<_BulkAction>(
                  tooltip: 'Bulk task actions',
                  onSelected: _runBulkAction,
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _BulkAction.complete,
                      child: Text('Complete selected'),
                    ),
                    PopupMenuItem(
                      value: _BulkAction.delete,
                      child: Text('Move selected to trash'),
                    ),
                    PopupMenuItem(
                      value: _BulkAction.archive,
                      child: Text('Archive selected'),
                    ),
                    PopupMenuDivider(),
                    PopupMenuItem(
                      value: _BulkAction.priority,
                      child: Text('Change priority'),
                    ),
                    PopupMenuItem(
                      value: _BulkAction.category,
                      child: Text('Change category'),
                    ),
                    PopupMenuItem(
                      value: _BulkAction.project,
                      child: Text('Assign project'),
                    ),
                    PopupMenuItem(
                      value: _BulkAction.tags,
                      child: Text('Add tags'),
                    ),
                  ],
                  icon: const Icon(Icons.playlist_add_check),
                ),
              IconButton(
                tooltip: _selectionMode ? 'Cancel selection' : 'Select tasks',
                onPressed: () => setState(() {
                  _selectionMode = !_selectionMode;
                  if (!_selectionMode) _selectedTaskIds.clear();
                }),
                icon: Icon(_selectionMode ? Icons.close : Icons.checklist),
              ),
              PopupMenuButton<_AppAction>(
                tooltip: 'More task tools',
                onSelected: _handleAppAction,
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: _AppAction.history,
                    child: Text('Archive, trash, and activity'),
                  ),
                  PopupMenuItem(
                    value: _AppAction.quickTask,
                    child: Text('Quick task'),
                  ),
                  PopupMenuItem(
                    value: _AppAction.matrix,
                    child: Text('Eisenhower Matrix'),
                  ),
                  PopupMenuItem(
                    value: _AppAction.productivity,
                    child: Text('Productivity and focus'),
                  ),
                ],
              ),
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
                    ...[
                      (TodoFilterOption.all, 'All Tasks'),
                      (TodoFilterOption.myDay, 'My Day'),
                      (TodoFilterOption.nextSevenDays, 'Next 7 Days'),
                      (TodoFilterOption.important, 'Important'),
                      (TodoFilterOption.favourites, 'Favourites'),
                      (TodoFilterOption.overdue, 'Overdue'),
                      (TodoFilterOption.recentlyAdded, 'Recently Added'),
                      (
                        TodoFilterOption.recentlyCompleted,
                        'Recently Completed',
                      ),
                    ].map(
                      (view) => _TaskViewChip(
                        label: view.$2,
                        count: view.$1 == TodoFilterOption.all
                            ? _controller.todos
                                  .where((todo) => !todo.isArchived)
                                  .length
                            : _controller.todosForFilter(view.$1).length,
                        selected: _controller.filter == view.$1,
                        onTap: () {
                          if (view.$1 == TodoFilterOption.all) {
                            _controller.clearAllFilters();
                          } else {
                            _controller.setFilter(
                              _controller.filter == view.$1
                                  ? TodoFilterOption.all
                                  : view.$1,
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              TodoSearch(
                controller: _searchController,
                onChanged: _controller.setSearchQuery,
                recentSearches: _controller.recentSearches,
                onSubmitted: (_) => _controller.recordSearch(),
                onSelectRecent: (value) {
                  _searchController.text = value;
                  _searchController.selection = TextSelection.collapsed(
                    offset: value.length,
                  );
                  _controller.setSearchQuery(value);
                  _controller.recordSearch();
                },
                onClearHistory: _controller.clearSearchHistory,
              ),
              TodoFilter(
                selectedFilter: _controller.filter,
                onFilterChanged: _controller.setFilter,
              ),
              TodoSort(
                selectedSort: _controller.sort,
                onSortChanged: _controller.setSort,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    TextButton.icon(
                      onPressed: _showAdvancedFilters,
                      icon: const Icon(Icons.tune),
                      label: Text(
                        'Combine (${_controller.advancedFilters.length})',
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _controller.clearAllFilters,
                      icon: const Icon(Icons.filter_alt_off),
                      label: const Text('Clear filters'),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Saved filter configurations',
                      onPressed: _manageSavedFilters,
                      icon: const Icon(Icons.bookmarks_outlined),
                    ),
                  ],
                ),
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
                              onTap: () {
                                if (_selectionMode) {
                                  setState(() {
                                    if (!_selectedTaskIds.add(todo.id)) {
                                      _selectedTaskIds.remove(todo.id);
                                    }
                                  });
                                } else {
                                  _editTodo(todo);
                                }
                              },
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
                              selectionMode: _selectionMode,
                              selected: _selectedTaskIds.contains(todo.id),
                              onSelectionChanged: (selected) {
                                setState(() {
                                  if (selected == true) {
                                    _selectedTaskIds.add(todo.id);
                                  } else {
                                    _selectedTaskIds.remove(todo.id);
                                  }
                                });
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

enum _BulkAction {
  complete,
  delete,
  archive,
  priority,
  category,
  project,
  tags,
}

enum _AppAction { history, quickTask, matrix, productivity }
