enum TodoPriority {
  low('Low', 1),
  medium('Medium', 2),
  high('High', 3);

  const TodoPriority(this.label, this.rank);

  final String label;
  final int rank;
}
