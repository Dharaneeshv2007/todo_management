import 'package:flutter/material.dart';
import '../models/todo.dart';

class TodoCard extends StatelessWidget {
  final Todo todo;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final ValueChanged<bool?> onCompleted;

  const TodoCard({
    super.key,
    required this.todo,
    required this.onTap,
    required this.onDelete,
    required this.onCompleted,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 6,
      ),
      child: ListTile(
        leading: Checkbox(
          value: todo.completed,
          onChanged: onCompleted,
        ),

        title: Text(
          todo.title,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w600,
            decoration: todo.completed
                ? TextDecoration.lineThrough
                : TextDecoration.none,
          ),
        ),

        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (todo.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  todo.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),

            const SizedBox(height: 6),

            Row(
              children: [
                if (todo.priority.isNotEmpty)
                  Chip(
                    label: Text(todo.priority),
                    visualDensity: VisualDensity.compact,
                  ),

                if (todo.category.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Chip(
                    label: Text(todo.category),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ],
            ),

            if (todo.dueDate != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  'Due: ${todo.dueDate!.day}/${todo.dueDate!.month}/${todo.dueDate!.year}',
                  style: TextStyle(
                    color: todo.dueDate!.isBefore(DateTime.now()) &&
                            !todo.completed
                        ? Colors.red
                        : null,
                    fontSize: 13,
                  ),
                ),
              ),
          ],
        ),

        trailing: IconButton(
          icon: const Icon(Icons.delete_outline),
          onPressed: onDelete,
        ),

        onTap: onTap,
      ),
    );
  }
}