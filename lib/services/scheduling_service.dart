import '../models/recurrence_rule.dart';
import '../models/task_reminder.dart';
import '../models/todo.dart';
import '../models/todo_status.dart';

class SchedulingService {
  const SchedulingService();

  bool isOverdue(Todo todo, DateTime now) {
    final dueDate = todo.dueDate;
    if (dueDate == null ||
        todo.completed ||
        todo.status == TodoStatus.cancelled) {
      return false;
    }
    if (todo.dueTime == null) {
      final comparisonNow = dueDate.isUtc ? now.toUtc() : now.toLocal();
      return _compareDate(
            dueDate.year,
            dueDate.month,
            dueDate.day,
            comparisonNow.year,
            comparisonNow.month,
            comparisonNow.day,
          ) <
          0;
    }
    return todo.dueAt!.isBefore(now);
  }

  DateTime? nextOccurrence(DateTime current, RecurrenceRule rule) {
    final date = _dateOnly(current);
    final next = switch (rule.frequency) {
      RecurrenceFrequency.daily => addCalendarDays(date, rule.interval),
      RecurrenceFrequency.weekdays => _nextWeekday(date),
      RecurrenceFrequency.weekly => addCalendarDays(date, 7 * rule.interval),
      RecurrenceFrequency.selectedWeekdays => _nextSelectedWeekday(
        date,
        rule.weekdays,
      ),
      RecurrenceFrequency.monthly ||
      RecurrenceFrequency.selectedDayOfMonth => _nextMonthly(date, rule),
      RecurrenceFrequency.yearly => _nextYearly(date, rule),
      RecurrenceFrequency.custom => _nextCustom(date, rule),
    };
    if (rule.endDate != null && !_onOrBefore(next, rule.endDate!)) {
      return null;
    }
    return next;
  }

  bool canGenerateOccurrence({
    required RecurrenceRule rule,
    required int nextOccurrenceIndex,
  }) {
    final limit = rule.repetitionCount;
    return limit == null || nextOccurrenceIndex <= limit;
  }

  DateTime? reminderTime(Todo todo, TaskReminder reminder) {
    if (!reminder.isEnabled) return null;
    final anchor = switch (reminder.anchor) {
      ReminderAnchor.scheduledStart => todo.startAt,
      ReminderAnchor.dueDate => todo.dueAt,
    };
    if (anchor == null) return null;
    return anchor.subtract(reminder.offset);
  }

  DateTime addCalendarDays(DateTime value, int days) {
    final date = DateTime.utc(value.year, value.month, value.day + days);
    return _withTimeZone(date.year, date.month, date.day, value);
  }

  int calendarDayDifference(DateTime from, DateTime to) {
    final fromUtc = DateTime.utc(from.year, from.month, from.day);
    final toUtc = DateTime.utc(to.year, to.month, to.day);
    return toUtc.difference(fromUtc).inDays;
  }

  DateTime _nextWeekday(DateTime current) {
    var candidate = addCalendarDays(current, 1);
    while (candidate.weekday == DateTime.saturday ||
        candidate.weekday == DateTime.sunday) {
      candidate = addCalendarDays(candidate, 1);
    }
    return candidate;
  }

  DateTime _nextSelectedWeekday(DateTime current, List<int> weekdays) {
    if (weekdays.isEmpty) {
      throw ArgumentError('Select at least one weekday.');
    }
    var candidate = addCalendarDays(current, 1);
    for (var days = 0; days < 7; days++) {
      if (weekdays.contains(candidate.weekday)) return candidate;
      candidate = addCalendarDays(candidate, 1);
    }
    throw StateError('Unable to find the next selected weekday.');
  }

  DateTime _nextMonthly(DateTime current, RecurrenceRule rule) {
    final monthOffset = rule.interval;
    final firstOfTargetMonth = _withTimeZone(
      current.year,
      current.month + monthOffset,
      1,
      current,
    );
    final targetDay = rule.dayOfMonth ?? rule.anchorDay ?? current.day;
    final lastDay = DateTime(
      firstOfTargetMonth.year,
      firstOfTargetMonth.month + 1,
      0,
    ).day;
    return _withTimeZone(
      firstOfTargetMonth.year,
      firstOfTargetMonth.month,
      targetDay.clamp(1, lastDay),
      current,
    );
  }

  DateTime _nextYearly(DateTime current, RecurrenceRule rule) {
    final month = rule.anchorMonth ?? current.month;
    final day = rule.anchorDay ?? current.day;
    final lastDay = DateTime(current.year + rule.interval, month + 1, 0).day;
    return _withTimeZone(
      current.year + rule.interval,
      month,
      day.clamp(1, lastDay),
      current,
    );
  }

  DateTime _nextCustom(DateTime current, RecurrenceRule rule) {
    return switch (rule.intervalUnit) {
      RecurrenceIntervalUnit.days => addCalendarDays(current, rule.interval),
      RecurrenceIntervalUnit.weeks => addCalendarDays(
        current,
        rule.interval * 7,
      ),
      RecurrenceIntervalUnit.months => _nextMonthly(current, rule),
      RecurrenceIntervalUnit.years => _nextYearly(current, rule),
    };
  }

  DateTime _dateOnly(DateTime value) =>
      _withTimeZone(value.year, value.month, value.day, value);

  DateTime _withTimeZone(int year, int month, int day, DateTime zoneSource) {
    if (zoneSource.isUtc) return DateTime.utc(year, month, day);
    return DateTime(year, month, day);
  }

  bool _onOrBefore(DateTime candidate, DateTime limit) {
    final adjusted = limit.isUtc ? candidate.toUtc() : candidate.toLocal();
    return _compareDate(
          adjusted.year,
          adjusted.month,
          adjusted.day,
          limit.year,
          limit.month,
          limit.day,
        ) <=
        0;
  }

  int _compareDate(
    int leftYear,
    int leftMonth,
    int leftDay,
    int rightYear,
    int rightMonth,
    int rightDay,
  ) {
    final year = leftYear.compareTo(rightYear);
    if (year != 0) return year;
    final month = leftMonth.compareTo(rightMonth);
    return month != 0 ? month : leftDay.compareTo(rightDay);
  }
}
