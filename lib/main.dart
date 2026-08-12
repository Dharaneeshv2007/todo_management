import 'package:flutter/material.dart';
import 'models/todo.dart';
import 'screens/add_todo_screen.dart';
import 'screens/edit_todo_screen.dart';
import 'storage/todo_storage.dart';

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

  @override
  void initState() {
    super.initState();
    loadTodos();
  }

  void loadTodos() {
    final savedTodos = TodoStorage.getTodos();

    setState(() {
      todos.addAll(savedTodos);
    });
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

  Future<void> deleteTodo(int index) async {
    setState(() {
      todos.removeAt(index);
    });

    await TodoStorage.saveTodos(todos);
  }

  Future<void> toggleTodo(Todo todo, bool value) async {
    setState(() {
      todo.completed = value;
    });

    await TodoStorage.saveTodos(todos);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Todos'),
      ),

      body: todos.isEmpty
          ? const Center(
              child: Text(
                'No Todos Yet',
                style: TextStyle(
                  fontSize: 20,
                ),
              ),
            )
          : ListView.builder(
              itemCount: todos.length,
              itemBuilder: (context, index) {
                final todo = todos[index];

                return ListTile(
                  leading: Checkbox(
                    value: todo.completed,
                    onChanged: (value) {
                      if (value != null) {
                        toggleTodo(todo, value);
                      }
                    },
                  ),

                  title: Text(
                    todo.title,
                    style: TextStyle(
                      decoration: todo.completed
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                  ),

                  subtitle: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
  '${todo.category} • ${todo.priority}',
),

    if (todo.dueDate != null)
      Text(
        'Due: ${todo.dueDate!.day}/${todo.dueDate!.month}/${todo.dueDate!.year}',
        style: const TextStyle(
          fontSize: 13,
        ),
      ),
  ],
),

                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit),
                        onPressed: () {
                          editTodo(todo);
                        },
                      ),

                      IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () {
                          deleteTodo(index);
                        },
                      ),
                    ],
                  ),
                );
              },
            ),

      floatingActionButton: FloatingActionButton(
        onPressed: addTodo,
        child: const Icon(Icons.add),
      ),
    );
  }
}