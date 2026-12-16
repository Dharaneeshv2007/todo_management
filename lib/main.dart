import 'package:flutter/material.dart';

import 'controllers/todo_controller.dart';
import 'repositories/in_memory_todo_repository.dart';
import 'repositories/todo_repository.dart';
import 'screens/home_screen.dart';

void main() {
  runApp(const TodoApp());
}

class TodoApp extends StatefulWidget {
  const TodoApp({super.key, this.repository});

  final TodoRepository? repository;

  @override
  State<TodoApp> createState() => _TodoAppState();
}

class _TodoAppState extends State<TodoApp> {
  late final TodoController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TodoController(
      repository: widget.repository ?? InMemoryTodoRepository(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Todo MVP',
      theme: ThemeData(useMaterial3: true),
      home: HomeScreen(controller: _controller),
    );
  }
}
