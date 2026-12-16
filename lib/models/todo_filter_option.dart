import 'todo_priority.dart';

enum TodoFilterOption {
  all('All'),
  pending('Pending'),
  completed('Completed'),
  highPriority('High Priority'),
  mediumPriority('Medium Priority'),
  lowPriority('Low Priority');

  const TodoFilterOption(this.label);

  final String label;

  TodoPriority? get priority {
    switch (this) {
      case TodoFilterOption.highPriority:
        return TodoPriority.high;
      case TodoFilterOption.mediumPriority:
        return TodoPriority.medium;
      case TodoFilterOption.lowPriority:
        return TodoPriority.low;
      case TodoFilterOption.all:
      case TodoFilterOption.pending:
      case TodoFilterOption.completed:
        return null;
    }
  }
}
