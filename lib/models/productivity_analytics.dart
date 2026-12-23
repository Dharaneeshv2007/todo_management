import 'todo_priority.dart';

enum ProductivityRangePreset {
  today('Today'),
  thisWeek('This week'),
  thisMonth('This month'),
  custom('Custom range');

  const ProductivityRangePreset(this.label);

  final String label;
}

class ProductivityDateRange {
  ProductivityDateRange({
    required DateTime start,
    required DateTime end,
    this.preset = ProductivityRangePreset.custom,
  }) : start = _dateOnly(start),
       end = _dateOnly(end) {
    if (this.end.isBefore(this.start)) {
      throw ArgumentError('Date range end cannot be before its start.');
    }
  }

  final DateTime start;
  final DateTime end;
  final ProductivityRangePreset preset;

  DateTime get endExclusive => DateTime(end.year, end.month, end.day + 1);
  int get dayCount =>
      DateTime.utc(
        end.year,
        end.month,
        end.day,
      ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
      1;

  bool contains(DateTime value) {
    final date = _dateOnly(value);
    return !date.isBefore(start) && date.isBefore(endExclusive);
  }

  String get label => '${_dateLabel(start)} – ${_dateLabel(end)}';

  factory ProductivityDateRange.forPreset(
    ProductivityRangePreset preset,
    DateTime now,
  ) {
    final today = _dateOnly(now);
    switch (preset) {
      case ProductivityRangePreset.today:
        return ProductivityDateRange(start: today, end: today, preset: preset);
      case ProductivityRangePreset.thisWeek:
        final monday = DateTime(
          today.year,
          today.month,
          today.day - today.weekday + 1,
        );
        return ProductivityDateRange(
          start: monday,
          end: DateTime(monday.year, monday.month, monday.day + 6),
          preset: preset,
        );
      case ProductivityRangePreset.thisMonth:
        final first = DateTime(today.year, today.month);
        return ProductivityDateRange(
          start: first,
          end: DateTime(today.year, today.month + 1, 0),
          preset: preset,
        );
      case ProductivityRangePreset.custom:
        return ProductivityDateRange(start: today, end: today, preset: preset);
    }
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String _dateLabel(DateTime value) =>
      '${value.month}/${value.day}/${value.year}';
}

class ProductivityDashboardStats {
  const ProductivityDashboardStats({
    required this.totalTasks,
    required this.completedTasks,
    required this.completedToday,
    required this.completedThisWeek,
    required this.completedThisMonth,
    required this.pendingTasks,
    required this.inProgressTasks,
    required this.overdueTasks,
    required this.dueTodayTasks,
    required this.upcomingTasks,
    required this.highPriorityTasks,
    required this.criticalPriorityTasks,
    required this.archivedTasks,
    required this.cancelledTasks,
    required this.completionRate,
  });

  final int totalTasks;
  final int completedTasks;
  final int completedToday;
  final int completedThisWeek;
  final int completedThisMonth;
  final int pendingTasks;
  final int inProgressTasks;
  final int overdueTasks;
  final int dueTodayTasks;
  final int upcomingTasks;
  final int highPriorityTasks;
  final int criticalPriorityTasks;
  final int archivedTasks;
  final int cancelledTasks;
  final double completionRate;

  int get unfinishedTasks => pendingTasks + inProgressTasks;
}

class ProductivityChartPoint {
  const ProductivityChartPoint({
    required this.label,
    required this.value,
    this.detail,
  });

  final String label;
  final double value;
  final String? detail;
}

class ProductivityProgress {
  const ProductivityProgress({
    required this.id,
    required this.label,
    required this.completed,
    required this.total,
  });

  final String id;
  final String label;
  final int completed;
  final int total;

  double get progress => total == 0 ? 0 : completed / total;
}

class WeekProductivityComparison {
  const WeekProductivityComparison({
    required this.currentWeek,
    required this.previousWeek,
  });

  final int currentWeek;
  final int previousWeek;

  int get difference => currentWeek - previousWeek;

  double? get percentChange {
    if (previousWeek == 0) return currentWeek == 0 ? 0 : null;
    return difference * 100 / previousWeek;
  }
}

class ProductivityAnalytics {
  ProductivityAnalytics({
    required this.range,
    required this.stats,
    required this.completionsInRange,
    required this.dailyCompletion,
    required this.weeklyCompletion,
    required this.monthlyTrend,
    required this.categoryProgress,
    required this.priorityDistribution,
    required this.projectProgress,
    required this.focusTimeByDay,
    required this.focusTimeInRange,
    required this.taskTimeInRange,
    required this.estimatedTimeForCompletedTasks,
    required this.actualTimeForCompletedTasks,
    required this.weekComparison,
    required this.mostProductiveWeekdays,
    required this.productiveDayStreak,
  });

  final ProductivityDateRange range;
  final ProductivityDashboardStats stats;
  final int completionsInRange;
  final List<ProductivityChartPoint> dailyCompletion;
  final List<ProductivityChartPoint> weeklyCompletion;
  final List<ProductivityChartPoint> monthlyTrend;
  final List<ProductivityProgress> categoryProgress;
  final Map<TodoPriority, int> priorityDistribution;
  final List<ProductivityProgress> projectProgress;
  final List<ProductivityChartPoint> focusTimeByDay;
  final Duration focusTimeInRange;
  final Duration taskTimeInRange;
  final Duration estimatedTimeForCompletedTasks;
  final Duration actualTimeForCompletedTasks;
  final WeekProductivityComparison weekComparison;
  final List<ProductivityChartPoint> mostProductiveWeekdays;
  final int productiveDayStreak;
}
