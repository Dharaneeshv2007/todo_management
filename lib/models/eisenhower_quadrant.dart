enum EisenhowerQuadrant {
  urgentImportant('Urgent and Important'),
  importantNotUrgent('Important but Not Urgent'),
  urgentNotImportant('Urgent but Not Important'),
  neither('Neither Urgent nor Important');

  const EisenhowerQuadrant(this.label);

  final String label;
}
