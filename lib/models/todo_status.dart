enum TodoStatus {
  notStarted('Not Started'),
  inProgress('In Progress'),
  completed('Completed'),
  onHold('On Hold'),
  cancelled('Cancelled');

  const TodoStatus(this.label);

  final String label;

  bool canTransitionTo(TodoStatus next) {
    if (this == next) {
      return true;
    }
    return switch (this) {
      TodoStatus.notStarted => {
        TodoStatus.inProgress,
        TodoStatus.completed,
        TodoStatus.onHold,
        TodoStatus.cancelled,
      }.contains(next),
      TodoStatus.inProgress => {
        TodoStatus.notStarted,
        TodoStatus.completed,
        TodoStatus.onHold,
        TodoStatus.cancelled,
      }.contains(next),
      TodoStatus.completed => {
        TodoStatus.notStarted,
        TodoStatus.inProgress,
      }.contains(next),
      TodoStatus.onHold => {
        TodoStatus.notStarted,
        TodoStatus.inProgress,
        TodoStatus.completed,
        TodoStatus.cancelled,
      }.contains(next),
      TodoStatus.cancelled => next == TodoStatus.notStarted,
    };
  }
}
