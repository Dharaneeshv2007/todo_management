import 'package:flutter/material.dart';

import '../controllers/todo_controller.dart';
import '../models/eisenhower_quadrant.dart';
import '../models/todo.dart';

class EisenhowerMatrixScreen extends StatelessWidget {
  const EisenhowerMatrixScreen({super.key, required this.controller});

  final TodoController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Eisenhower Matrix')),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          return ListView(
            padding: const EdgeInsets.all(12),
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text(
                  'Assign each task to a quadrant manually. No automatic '
                  'prioritization is applied.',
                ),
              ),
              ...EisenhowerQuadrant.values.map(
                (quadrant) => _QuadrantSection(
                  quadrant: quadrant,
                  todos: controller.todos
                      .where((todo) => todo.matrixQuadrant == quadrant)
                      .toList(),
                  controller: controller,
                ),
              ),
              _QuadrantSection(
                quadrant: null,
                todos: controller.todos
                    .where((todo) => todo.matrixQuadrant == null)
                    .toList(),
                controller: controller,
              ),
            ],
          );
        },
      ),
    );
  }
}

class _QuadrantSection extends StatelessWidget {
  const _QuadrantSection({
    required this.quadrant,
    required this.todos,
    required this.controller,
  });

  final EisenhowerQuadrant? quadrant;
  final List<Todo> todos;
  final TodoController controller;

  @override
  Widget build(BuildContext context) {
    final title = quadrant?.label ?? 'Unassigned';
    return Card(
      child: ExpansionTile(
        initiallyExpanded: quadrant != null,
        title: Text('$title (${todos.length})'),
        children: todos
            .map(
              (todo) => ListTile(
                title: Text(todo.title),
                subtitle: Text(todo.priority.label),
                trailing: Tooltip(
                  message: 'Assign matrix quadrant',
                  child: DropdownButton<EisenhowerQuadrant?>(
                    value: todo.matrixQuadrant,
                    items: [
                      const DropdownMenuItem<EisenhowerQuadrant?>(
                        value: null,
                        child: Text('Unassigned'),
                      ),
                      ...EisenhowerQuadrant.values.map(
                        (value) => DropdownMenuItem<EisenhowerQuadrant?>(
                          value: value,
                          child: Text(value.label),
                        ),
                      ),
                    ],
                    onChanged: (value) =>
                        controller.assignMatrixQuadrant(todo.id, value),
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}
