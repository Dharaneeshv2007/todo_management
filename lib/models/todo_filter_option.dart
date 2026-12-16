import 'todo_priority.dart';

enum TodoFilterOption {
  all('All'),
  pending('Pending'),
  completed('Completed'),
  inProgress('In Progress'),
  onHold('On Hold'),
  cancelled('Cancelled'),
  highPriority('High Priority'),
  mediumPriority('Medium Priority'),
  lowPriority('Low Priority'),
  criticalPriority('Critical Priority'),
  overdue('Overdue'),
  dueToday('Due Today'),
  upcoming('Upcoming'),
  recentlyModified('Recently Modified'),
  important('Important'),
  favourites('Favourites');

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
      case TodoFilterOption.criticalPriority:
        return TodoPriority.critical;
      case TodoFilterOption.all:
      case TodoFilterOption.pending:
      case TodoFilterOption.completed:
      case TodoFilterOption.inProgress:
      case TodoFilterOption.onHold:
      case TodoFilterOption.cancelled:
      case TodoFilterOption.overdue:
      case TodoFilterOption.dueToday:
      case TodoFilterOption.upcoming:
      case TodoFilterOption.recentlyModified:
      case TodoFilterOption.important:
      case TodoFilterOption.favourites:
        return null;
    }
  }
}
