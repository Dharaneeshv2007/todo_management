import 'package:flutter/material.dart';

import '../models/todo_input.dart';
import '../widgets/todo_form.dart';

class AddTodoScreen extends StatelessWidget {
  const AddTodoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add Todo')),
      body: TodoForm(
        submitLabel: 'Save Todo',
        onSaved: (input) => Navigator.pop<TodoInput>(context, input),
      ),
    );
  }
}
