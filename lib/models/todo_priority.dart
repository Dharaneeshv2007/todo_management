enum TodoPriority {
  critical('Critical', 4),
  high('High', 3),
  medium('Medium', 2),
  low('Low', 1);

  const TodoPriority(this.label, this.rank);

  final String label;
  final int rank;
}
