import 'package:flutter/material.dart';
import 'widgets/todo_stats.dart';
import 'models/todo.dart';
import 'screens/add_todo_screen.dart';
import 'screens/edit_todo_screen.dart';
import 'storage/todo_storage.dart';

import 'widgets/todo_card.dart';
import 'widgets/todo_search.dart';
import 'widgets/todo_filter.dart';
import 'widgets/todo_sort.dart';
import 'widgets/empty_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await TodoStorage.init();

  runApp(const TodoApp());
}

class TodoApp extends StatelessWidget {
  const TodoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Todo MVP',
      theme: ThemeData(
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<Todo> todos = [];

  final TextEditingController searchController =
      TextEditingController();

  String searchQuery = '';

  String selectedFilter = 'All';

  String selectedSort = 'Default';

  @override
  void initState() {
    super.initState();
    loadTodos();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void loadTodos() {
    final savedTodos = TodoStorage.getTodos();

    setState(() {
      todos.addAll(savedTodos);
    });
  }

  List<Todo> get filteredTodos {
    List<Todo> result = List.from(todos);

    // SEARCH
    if (searchQuery.trim().isNotEmpty) {
      final query = searchQuery.toLowerCase().trim();

      result = result.where((todo) {
        return todo.title.toLowerCase().contains(query) ||
            todo.description.toLowerCase().contains(query) ||
            todo.category.toLowerCase().contains(query) ||
            todo.priority.toLowerCase().contains(query);
      }).toList();
    }

    // FILTER
    switch (selectedFilter) {
      case 'Pending':
        result = result
            .where((todo) => !todo.completed)
            .toList();
        break;

      case 'Completed':
        result = result
            .where((todo) => todo.completed)
            .toList();
        break;

      case 'High Priority':
        result = result
            .where(
              (todo) =>
                  todo.priority.toLowerCase() == 'high',
            )
            .toList();
        break;

      case 'Medium Priority':
        result = result
            .where(
              (todo) =>
                  todo.priority.toLowerCase() == 'medium',
            )
            .toList();
        break;

      case 'Low Priority':
        result = result
            .where(
              (todo) =>
                  todo.priority.toLowerCase() == 'low',
            )
            .toList();
        break;

      case 'All':
        break;
    }

    // SORT
    switch (selectedSort) {
      case 'Priority: High → Low':
        result.sort(
          (a, b) => priorityValue(b.priority)
              .compareTo(priorityValue(a.priority)),
        );
        break;

      case 'Priority: Low → High':
        result.sort(
          (a, b) => priorityValue(a.priority)
              .compareTo(priorityValue(b.priority)),
        );
        break;

      case 'Due Date: Earliest':
        result.sort((a, b) {
          if (a.dueDate == null && b.dueDate == null) {
            return 0;
          }

          if (a.dueDate == null) {
            return 1;
          }

          if (b.dueDate == null) {
            return -1;
          }

          return a.dueDate!.compareTo(b.dueDate!);
        });
        break;

      case 'Due Date: Latest':
        result.sort((a, b) {
          if (a.dueDate == null && b.dueDate == null) {
            return 0;
          }

          if (a.dueDate == null) {
            return 1;
          }

          if (b.dueDate == null) {
            return -1;
          }

          return b.dueDate!.compareTo(a.dueDate!);
        });
        break;

      case 'Default':
        break;
    }

    return result;
  }

  int priorityValue(String priority) {
    switch (priority.toLowerCase()) {
      case 'high':
        return 3;
      case 'medium':
        return 2;
      case 'low':
        return 1;
      default:
        return 0;
    }
  }

  Future<void> addTodo() async {
    final todo = await Navigator.push<Todo>(
      context,
      MaterialPageRoute(
        builder: (context) => const AddTodoScreen(),
      ),
    );

    if (todo != null) {
      setState(() {
        todos.add(todo);
      });

      await TodoStorage.saveTodos(todos);
    }
  }

  Future<void> editTodo(Todo todo) async {
    await Navigator.push<Todo>(
      context,
      MaterialPageRoute(
        builder: (context) => EditTodoScreen(
          todo: todo,
        ),
      ),
    );

    setState(() {});

    await TodoStorage.saveTodos(todos);
  }

  Future<void> deleteTodo(Todo todo) async {
    setState(() {
      todos.remove(todo);
    });

    await TodoStorage.saveTodos(todos);
  }

  Future<void> toggleTodo(
    Todo todo,
    bool value,
  ) async {
    setState(() {
      todo.completed = value;
    });

    await TodoStorage.saveTodos(todos);
  }

  void clearSearch() {
    searchController.clear();

    setState(() {
      searchQuery = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final visibleTodos = filteredTodos;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Todos'),
      ),

      body: Column(
        children: [
          TodoStats(
  todos: todos,
),
          TodoSearch(
            controller: searchController,
            onChanged: (value) {
              setState(() {
                searchQuery = value;
              });
            },
          ),

          // FILTER
          TodoFilter(
            selectedFilter: selectedFilter,
            onFilterChanged: (value) {
              setState(() {
                selectedFilter = value;
              });
            },
          ),

          // SORT
          TodoSort(
            selectedSort: selectedSort,
            onSortChanged: (value) {
              setState(() {
                selectedSort = value;
              });
            },
          ),

          const Divider(),

          // TODO LIST
          Expanded(
            child: visibleTodos.isEmpty
                ? EmptyState(
                    title: searchQuery.isNotEmpty
                        ? 'No Matching Todos'
                        : selectedFilter == 'All'
                            ? 'No Todos Yet'
                            : 'No Todos Found',
                    message: searchQuery.isNotEmpty
                        ? 'Try a different search.'
                        : 'Add a new todo to get started.',
                  )
                : ListView.builder(
                    itemCount: visibleTodos.length,
                    itemBuilder: (context, index) {
                      final todo = visibleTodos[index];

                      return TodoCard(
                        todo: todo,

                        // Tap card → Edit
                        onTap: () {
                          editTodo(todo);
                        },

                        // Delete
                        onDelete: () {
                          deleteTodo(todo);
                        },

                        // Complete / Uncomplete
                        onCompleted: (value) {
                          if (value != null) {
                            toggleTodo(todo, value);
                          }
                        },
                      );
                    },
                  ),
          ),
        ],
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: addTodo,
        child: const Icon(Icons.add),
      ),
    );
  }
}