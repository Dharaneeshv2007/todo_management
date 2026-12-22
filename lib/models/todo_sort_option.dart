enum TodoSortOption {
  defaultOrder('Default'),
  priorityHighToLow('Priority: High → Low'),
  priorityLowToHigh('Priority: Low → High'),
  dueDateEarliest('Due Date: Earliest'),
  dueDateLatest('Due Date: Latest'),
  recentlyCreated('Recently Created'),
  recentlyUpdated('Recently Updated'),
  alphabetical('Alphabetical'),
  estimatedDuration('Estimated Duration'),
  completionStatus('Completion Status');

  const TodoSortOption(this.label);

  final String label;
}
