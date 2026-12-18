enum RecurrenceFrequency {
  daily,
  weekdays,
  weekly,
  selectedWeekdays,
  monthly,
  selectedDayOfMonth,
  yearly,
  custom,
}

enum RecurrenceIntervalUnit { days, weeks, months, years }

class RecurrenceRule {
  RecurrenceRule({
    required this.frequency,
    this.interval = 1,
    this.intervalUnit = RecurrenceIntervalUnit.days,
    List<int> weekdays = const [],
    this.dayOfMonth,
    this.anchorMonth,
    this.anchorDay,
    DateTime? endDate,
    this.repetitionCount,
  }) : weekdays = List.unmodifiable(weekdays.toSet().toList()..sort()),
       endDate = endDate == null ? null : _dateOnly(endDate) {
    if (interval < 1) {
      throw ArgumentError.value(
        interval,
        'interval',
        'Interval must be at least one.',
      );
    }
    if (this.weekdays.any(
      (day) => day < DateTime.monday || day > DateTime.sunday,
    )) {
      throw ArgumentError.value(
        weekdays,
        'weekdays',
        'Weekdays must be 1 through 7.',
      );
    }
    if (frequency == RecurrenceFrequency.selectedWeekdays &&
        this.weekdays.isEmpty) {
      throw ArgumentError('Select at least one weekday.');
    }
    if (frequency == RecurrenceFrequency.selectedDayOfMonth &&
        (dayOfMonth == null || dayOfMonth! < 1 || dayOfMonth! > 31)) {
      throw ArgumentError.value(
        dayOfMonth,
        'dayOfMonth',
        'Select a day from 1 to 31.',
      );
    }
    if (anchorMonth != null && (anchorMonth! < 1 || anchorMonth! > 12)) {
      throw ArgumentError.value(anchorMonth, 'anchorMonth');
    }
    if (anchorDay != null && (anchorDay! < 1 || anchorDay! > 31)) {
      throw ArgumentError.value(anchorDay, 'anchorDay');
    }
    if (repetitionCount != null && repetitionCount! < 0) {
      throw ArgumentError.value(
        repetitionCount,
        'repetitionCount',
        'Repetition count cannot be negative.',
      );
    }
  }

  final RecurrenceFrequency frequency;
  final int interval;
  final RecurrenceIntervalUnit intervalUnit;
  final List<int> weekdays;
  final int? dayOfMonth;
  final int? anchorMonth;
  final int? anchorDay;
  final DateTime? endDate;
  final int? repetitionCount;

  RecurrenceRule copyWith({
    RecurrenceFrequency? frequency,
    int? interval,
    RecurrenceIntervalUnit? intervalUnit,
    List<int>? weekdays,
    int? dayOfMonth,
    int? anchorMonth,
    int? anchorDay,
    DateTime? endDate,
    int? repetitionCount,
    bool clearDayOfMonth = false,
    bool clearAnchor = false,
    bool clearEndDate = false,
    bool clearRepetitionCount = false,
  }) {
    return RecurrenceRule(
      frequency: frequency ?? this.frequency,
      interval: interval ?? this.interval,
      intervalUnit: intervalUnit ?? this.intervalUnit,
      weekdays: weekdays ?? this.weekdays,
      dayOfMonth: clearDayOfMonth ? null : dayOfMonth ?? this.dayOfMonth,
      anchorMonth: clearAnchor ? null : anchorMonth ?? this.anchorMonth,
      anchorDay: clearAnchor ? null : anchorDay ?? this.anchorDay,
      endDate: clearEndDate ? null : endDate ?? this.endDate,
      repetitionCount: clearRepetitionCount
          ? null
          : repetitionCount ?? this.repetitionCount,
    );
  }

  static DateTime _dateOnly(DateTime value) => value.isUtc
      ? DateTime.utc(value.year, value.month, value.day)
      : DateTime(value.year, value.month, value.day);
}
