enum CalendarView {
  all('All tasks'),
  today('Today'),
  tomorrow('Tomorrow'),
  week('This week'),
  month('This month'),
  upcomingDeadlines('Upcoming deadlines');

  const CalendarView(this.label);

  final String label;
}
