import 'package:flutter/material.dart';

import '../controllers/todo_controller.dart';
import '../models/todo_input.dart';
import '../widgets/todo_form.dart';

class AddTodoScreen extends StatelessWidget {
  const AddTodoScreen({super.key, required this.controller});

  final TodoController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Todo')),
      body: TodoForm(
        controller: controller,
        submitLabel: 'Save Todo',
        onSaved: (input) => Navigator.pop<TodoInput>(context, input),
      ),
    );
  }
}
