import 'dart:async';

import 'package:flutter/material.dart';

import '../controllers/todo_controller.dart';
import '../models/todo.dart';
import '../models/todo_filter_option.dart';
import '../models/todo_input.dart';
import '../repositories/todo_repository.dart';
import '../widgets/empty_state.dart';
import '../widgets/todo_card.dart';
import '../widgets/todo_filter.dart';
import '../widgets/todo_search.dart';
import '../widgets/todo_sort.dart';
import '../widgets/todo_stats.dart';
import 'add_todo_screen.dart';
import 'edit_todo_screen.dart';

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
      MaterialPageRoute(builder: (context) => const AddTodoScreen()),
    );
    if (input == null || !mounted) {
      return;
    }
    await _runMutation(() async {
      await _controller.addTodo(input);
    });
  }

  Future<void> _editTodo(Todo todo) async {
    final input = await Navigator.push<TodoInput>(
      context,
      MaterialPageRoute(builder: (context) => EditTodoScreen(todo: todo)),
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
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final todos = _controller.todos;
        final visibleTodos = _controller.visibleTodos;
        final hasSearch = _controller.searchQuery.trim().isNotEmpty;

        return Scaffold(
          appBar: AppBar(title: const Text('My Todos')),
          body: Column(
            children: [
              TodoStats(todos: todos),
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
                    : visibleTodos.isEmpty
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
                    : ListView.builder(
                        itemCount: visibleTodos.length,
                        itemBuilder: (context, index) {
                          final todo = visibleTodos[index];
                          return TodoCard(
                            todo: todo,
                            onTap: () => _editTodo(todo),
                            onDelete: () => _runMutation(
                              () => _controller.deleteTodo(todo.id),
                            ),
                            onCompleted: (value) {
                              if (value != null) {
                                _runMutation(
                                  () =>
                                      _controller.setCompleted(todo.id, value),
                                );
                              }
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton(
            onPressed: _addTodo,
            child: const Icon(Icons.add),
          ),
        );
      },
    );
  }
}
