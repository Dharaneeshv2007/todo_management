import 'package:flutter/material.dart';

import '../controllers/todo_controller.dart';
import '../models/todo.dart';
import '../models/todo_input.dart';
import '../widgets/subtask_checklist.dart';
import '../widgets/todo_form.dart';

class EditTodoScreen extends StatelessWidget {
  const EditTodoScreen({
    super.key,
    required this.todo,
    required this.controller,
  });

  final Todo todo;
  final TodoController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Edit Todo')),
      body: TodoForm(
        controller: controller,
        initialValue: TodoInput.fromTodo(todo),
        submitLabel: 'Save Changes',
        additionalContent: SubtaskChecklist(
          controller: controller,
          parentId: todo.id,
        ),
        onSaved: (input) => Navigator.pop<TodoInput>(context, input),
      ),
    );
  }
}
