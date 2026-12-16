enum TodoSortOption {
  defaultOrder('Default'),
  priorityHighToLow('Priority: High → Low'),
  priorityLowToHigh('Priority: Low → High'),
  dueDateEarliest('Due Date: Earliest'),
  dueDateLatest('Due Date: Latest');

  const TodoSortOption(this.label);

  final String label;
}
