import 'package:flutter/material.dart';

import '../models/todo.dart';
import '../models/todo_input.dart';
import '../widgets/todo_form.dart';

class EditTodoScreen extends StatelessWidget {
  const EditTodoScreen({super.key, required this.todo});

  final Todo todo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Todo')),
      body: TodoForm(
        initialValue: TodoInput.fromTodo(todo),
        submitLabel: 'Save Changes',
        onSaved: (input) => Navigator.pop<TodoInput>(context, input),
      ),
    );
  }
}
