import '../models/todo.dart';
import '../models/todo_status.dart';

class CalendarScheduleService {
  const CalendarScheduleService();

  List<Todo> forDay(Iterable<Todo> todos, DateTime day) {
    return todos.where((todo) => _intersectsDay(todo, day)).toList()
      ..sort(_compareSchedule);
  }

  List<Todo> forWeek(Iterable<Todo> todos, DateTime dayInWeek) {
    final date = _dateOnly(dayInWeek);
    final monday = _addCalendarDays(date, 1 - date.weekday);
    final nextMonday = _addCalendarDays(monday, 7);
    return todos
        .where((todo) => _intersectsRange(todo, monday, nextMonday))
        .toList()
      ..sort(_compareSchedule);
  }

  List<Todo> forMonth(Iterable<Todo> todos, DateTime month) {
    final first = _withZone(month.year, month.month, 1, month);
    final nextMonth = _withZone(month.year, month.month + 1, 1, month);
    return todos
        .where((todo) => _intersectsRange(todo, first, nextMonth))
        .toList()
      ..sort(_compareSchedule);
  }

  List<Todo> upcomingDeadlines(
    Iterable<Todo> todos, {
    required DateTime now,
    int days = 30,
  }) {
    if (days < 0) throw ArgumentError.value(days, 'days');
    final cutoff = now.add(Duration(days: days));
    return todos
        .where(
          (todo) =>
              todo.dueAt != null &&
              !todo.completed &&
              todo.status != TodoStatus.cancelled &&
              !todo.dueAt!.isBefore(now) &&
              !todo.dueAt!.isAfter(cutoff),
        )
        .toList()
      ..sort(_compareSchedule);
  }

  bool _intersectsDay(Todo todo, DateTime date) {
    final day = _dateOnly(date);
    final start = todo.startDate;
    final due = todo.dueDate;
    if (start != null &&
        due != null &&
        !_dateBefore(day, start) &&
        !_dateBefore(due, day)) {
      return true;
    }
    return (start != null && _sameDate(start, day)) ||
        (due != null && _sameDate(due, day));
  }

  bool _intersectsRange(Todo todo, DateTime from, DateTime until) {
    final start = todo.startDate;
    final due = todo.dueDate;
    if (start != null && due != null) {
      return _dateBefore(start, until) && !_dateBefore(due, from);
    }
    final date = start ?? due;
    return date != null && !_dateBefore(date, from) && _dateBefore(date, until);
  }

  int _compareSchedule(Todo a, Todo b) {
    final aSchedule = a.startAt ?? a.dueAt;
    final bSchedule = b.startAt ?? b.dueAt;
    if (aSchedule == null && bSchedule == null) return 0;
    if (aSchedule == null) return 1;
    if (bSchedule == null) return -1;
    return aSchedule.compareTo(bSchedule);
  }

  bool _sameDate(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _dateBefore(DateTime a, DateTime b) {
    final left = DateTime.utc(a.year, a.month, a.day);
    final right = DateTime.utc(b.year, b.month, b.day);
    return left.isBefore(right);
  }

  DateTime _dateOnly(DateTime value) =>
      _withZone(value.year, value.month, value.day, value);

  DateTime _addCalendarDays(DateTime value, int days) {
    final date = DateTime.utc(value.year, value.month, value.day + days);
    return _withZone(date.year, date.month, date.day, value);
  }

  DateTime _withZone(int year, int month, int day, DateTime zone) =>
      zone.isUtc ? DateTime.utc(year, month, day) : DateTime(year, month, day);
}
