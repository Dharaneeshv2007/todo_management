class ScheduleValidation {
  const ScheduleValidation._();

  static void validate({
    required DateTime? startDate,
    required DateTime? dueDate,
    required Duration? startTime,
    required Duration? dueTime,
    required Duration? endTime,
    required Duration? estimatedDuration,
    required bool isAllDay,
  }) {
    final comparableStart = startDate == null || dueDate == null
        ? null
        : dueDate.isUtc
        ? startDate.toUtc()
        : startDate.toLocal();
    if (comparableStart != null &&
        dueDate != null &&
        _compareDate(comparableStart, dueDate) > 0) {
      throw ArgumentError('Due date cannot be before the start date.');
    }
    if (startDate != null &&
        dueDate != null &&
        comparableStart != null &&
        _compareDate(comparableStart, dueDate) == 0 &&
        startTime != null &&
        dueTime != null &&
        dueTime < startTime) {
      throw ArgumentError('Due time cannot be before the start time.');
    }
    if (startTime != null && endTime != null && endTime <= startTime) {
      throw ArgumentError('End time must be after start time.');
    }
    if (estimatedDuration != null && estimatedDuration <= Duration.zero) {
      throw ArgumentError('Estimated duration must be greater than zero.');
    }
    if (dueTime != null && dueDate == null) {
      throw ArgumentError('A due time requires a due date.');
    }
    if (isAllDay && (startTime != null || dueTime != null || endTime != null)) {
      throw ArgumentError('All-day tasks cannot have start or due times.');
    }
    for (final time in [startTime, dueTime, endTime]) {
      if (time != null &&
          (time.isNegative || time >= const Duration(days: 1))) {
        throw ArgumentError('Task times must be within one day.');
      }
    }
  }

  static int _compareDate(DateTime a, DateTime b) {
    final year = a.year.compareTo(b.year);
    if (year != 0) return year;
    final month = a.month.compareTo(b.month);
    return month != 0 ? month : a.day.compareTo(b.day);
  }
}
