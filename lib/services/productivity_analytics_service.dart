import '../models/productivity_analytics.dart';
import '../models/productivity_models.dart';
import '../models/task_category.dart';
import '../models/todo.dart';
import '../models/todo_priority.dart';
import '../models/todo_project.dart';
import '../models/todo_status.dart';
import 'scheduling_service.dart';

class ProductivityAnalyticsService {
  const ProductivityAnalyticsService({
    this.schedulingService = const SchedulingService(),
  });

  final SchedulingService schedulingService;

  ProductivityAnalytics analyze({
    required Iterable<Todo> todos,
    Iterable<Todo> trashedTodos = const [],
    Iterable<TodoProject> projects = const [],
    Iterable<TaskCategory> categories = const [],
    Iterable<FocusSessionRecord> focusSessions = const [],
    Iterable<TaskTimeRecord> taskTimeRecords = const [],
    required ProductivityDateRange range,
    required DateTime now,
  }) {
    final trashIds = trashedTodos.map((todo) => todo.id).toSet();
    final currentTasks = _uniqueTasks(todos, trashedTodos);
    final activeTasks = currentTasks
        .where((todo) => !todo.isArchived && !trashIds.contains(todo.id))
        .toList();
    final archivedTasks = currentTasks
        .where((todo) => todo.isArchived && !trashIds.contains(todo.id))
        .toList();
    final completionDates = _completionDates(currentTasks);
    final completionCounts = _countByDate(completionDates);
    final completedInRange = currentTasks
        .where(
          (todo) =>
              todo.status == TodoStatus.completed &&
              todo.actualCompletedAt != null &&
              range.contains(todo.actualCompletedAt!),
        )
        .toList();
    final today = _dateOnly(now);
    final tomorrow = _nextDate(today);
    final upcomingEnd = DateTime(today.year, today.month, today.day + 8);
    final actionableTasks = activeTasks
        .where((todo) => todo.status != TodoStatus.cancelled)
        .toList();
    final completedCount = activeTasks
        .where((todo) => todo.status == TodoStatus.completed)
        .length;
    final categoryProgress = _categoryProgress(activeTasks, categories);
    final projectProgress = _projectProgress(activeTasks, projects);
    final priorityDistribution = {
      for (final priority in TodoPriority.values)
        priority: activeTasks.where((todo) => todo.priority == priority).length,
    };
    final sessions = focusSessions.toList();
    final taskRecords = taskTimeRecords.toList();
    final focusInRange = sessions
        .where((session) => range.contains(session.completedAt))
        .toList();
    final taskTimeInRange = taskRecords
        .where((record) => range.contains(record.stoppedAt))
        .fold<Duration>(
          Duration.zero,
          (total, record) => total + record.duration,
        );
    final completedIds = completedInRange.map((todo) => todo.id).toSet();
    final estimatedTime = completedInRange.fold<Duration>(
      Duration.zero,
      (total, todo) => total + (todo.estimatedDuration ?? Duration.zero),
    );
    final actualTime = taskRecords
        .where((record) => completedIds.contains(record.taskId))
        .fold<Duration>(
          Duration.zero,
          (total, record) => total + record.duration,
        );
    final currentWeekStart = _weekStart(today);
    final currentWeekEnd = DateTime(
      currentWeekStart.year,
      currentWeekStart.month,
      currentWeekStart.day + 7,
    );
    final previousWeekStart = DateTime(
      currentWeekStart.year,
      currentWeekStart.month,
      currentWeekStart.day - 7,
    );
    final currentMonthStart = DateTime(today.year, today.month);
    final currentMonthEnd = DateTime(today.year, today.month + 1);
    final currentWeekCount = _countBetween(
      completionDates,
      currentWeekStart,
      currentWeekStart.add(const Duration(days: 7)),
    );
    final previousWeekCount = _countBetween(
      completionDates,
      previousWeekStart,
      currentWeekStart,
    );
    final stats = ProductivityDashboardStats(
      totalTasks: activeTasks.length,
      completedTasks: completedCount,
      completedToday: _countBetween(completionDates, today, _nextDate(today)),
      completedThisWeek: _countBetween(
        completionDates,
        currentWeekStart,
        currentWeekEnd,
      ),
      completedThisMonth: _countBetween(
        completionDates,
        currentMonthStart,
        currentMonthEnd,
      ),
      pendingTasks: activeTasks
          .where(
            (todo) =>
                todo.status == TodoStatus.notStarted ||
                todo.status == TodoStatus.onHold,
          )
          .length,
      inProgressTasks: activeTasks
          .where((todo) => todo.status == TodoStatus.inProgress)
          .length,
      overdueTasks: activeTasks
          .where((todo) => schedulingService.isOverdue(todo, now))
          .length,
      dueTodayTasks: activeTasks
          .where(
            (todo) =>
                todo.status != TodoStatus.completed &&
                todo.status != TodoStatus.cancelled &&
                todo.dueDate != null &&
                _dateOnly(todo.dueDate!) == today,
          )
          .length,
      upcomingTasks: activeTasks
          .where(
            (todo) =>
                todo.status != TodoStatus.completed &&
                todo.status != TodoStatus.cancelled &&
                todo.dueDate != null &&
                !_dateOnly(todo.dueDate!).isBefore(tomorrow) &&
                _dateOnly(todo.dueDate!).isBefore(upcomingEnd),
          )
          .length,
      highPriorityTasks: activeTasks
          .where((todo) => todo.priority.rank >= TodoPriority.high.rank)
          .length,
      criticalPriorityTasks: activeTasks
          .where((todo) => todo.priority == TodoPriority.critical)
          .length,
      archivedTasks: archivedTasks.length,
      cancelledTasks: activeTasks
          .where((todo) => todo.status == TodoStatus.cancelled)
          .length,
      completionRate: actionableTasks.isEmpty
          ? 0
          : completedCount / actionableTasks.length,
    );

    return ProductivityAnalytics(
      range: range,
      stats: stats,
      completionsInRange: completedInRange.length,
      dailyCompletion: _dailyBuckets(range, completionCounts),
      weeklyCompletion: _weeklyBuckets(today, completionCounts),
      monthlyTrend: _monthlyBuckets(now, completionCounts),
      categoryProgress: categoryProgress,
      priorityDistribution: Map.unmodifiable(priorityDistribution),
      projectProgress: projectProgress,
      focusTimeByDay: _focusBuckets(range, focusInRange),
      focusTimeInRange: focusInRange.fold<Duration>(
        Duration.zero,
        (total, session) => total + session.duration,
      ),
      taskTimeInRange: taskTimeInRange,
      estimatedTimeForCompletedTasks: estimatedTime,
      actualTimeForCompletedTasks: actualTime,
      weekComparison: WeekProductivityComparison(
        currentWeek: currentWeekCount,
        previousWeek: previousWeekCount,
      ),
      mostProductiveWeekdays: _weekdayAverages(range, completionCounts),
      productiveDayStreak: _productiveStreak(today, completionDates),
    );
  }

  List<Todo> _uniqueTasks(Iterable<Todo> todos, Iterable<Todo> trashedTodos) {
    final byId = <String, Todo>{};
    for (final todo in [...todos, ...trashedTodos]) {
      byId[todo.id] = todo;
    }
    return byId.values.toList();
  }

  List<DateTime> _completionDates(Iterable<Todo> todos) => todos
      .where(
        (todo) =>
            todo.status == TodoStatus.completed &&
            todo.actualCompletedAt != null,
      )
      .map((todo) => _dateOnly(todo.actualCompletedAt!))
      .toList();

  Map<DateTime, int> _countByDate(Iterable<DateTime> dates) {
    final counts = <DateTime, int>{};
    for (final date in dates) {
      counts.update(date, (value) => value + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  int _countBetween(
    Iterable<DateTime> dates,
    DateTime start,
    DateTime endExclusive,
  ) => dates
      .where((date) => !date.isBefore(start) && date.isBefore(endExclusive))
      .length;

  List<ProductivityChartPoint> _dailyBuckets(
    ProductivityDateRange range,
    Map<DateTime, int> counts,
  ) {
    final points = <ProductivityChartPoint>[];
    var date = range.start;
    while (!date.isAfter(range.end)) {
      final value = counts[date] ?? 0;
      points.add(
        ProductivityChartPoint(
          label: '${date.month}/${date.day}',
          value: value.toDouble(),
          detail: '$value completed',
        ),
      );
      date = _nextDate(date);
    }
    return points;
  }

  List<ProductivityChartPoint> _weeklyBuckets(
    DateTime now,
    Map<DateTime, int> counts,
  ) {
    var date = _weekStart(now);
    return List.generate(7, (_) {
      final value = counts[date] ?? 0;
      final point = ProductivityChartPoint(
        label: _weekdayLabel(date.weekday),
        value: value.toDouble(),
        detail: '$value completed',
      );
      date = _nextDate(date);
      return point;
    });
  }

  List<ProductivityChartPoint> _monthlyBuckets(
    DateTime now,
    Map<DateTime, int> counts,
  ) {
    final firstMonth = DateTime(now.year, now.month - 11);
    return List.generate(12, (index) {
      final month = DateTime(firstMonth.year, firstMonth.month + index);
      var total = 0;
      for (final entry in counts.entries) {
        if (entry.key.year == month.year && entry.key.month == month.month) {
          total += entry.value;
        }
      }
      return ProductivityChartPoint(
        label: _monthLabel(month.month),
        value: total.toDouble(),
        detail: '${month.year}: $total completed',
      );
    });
  }

  List<ProductivityProgress> _categoryProgress(
    List<Todo> tasks,
    Iterable<TaskCategory> categories,
  ) {
    final names = {for (final item in categories) item.id: item.name};
    final ids =
        <String>{
          ...names.keys,
          ...tasks.map((todo) => todo.categoryId ?? todo.category.name),
        }.toList()..sort((first, second) {
          final firstName = names[first] ?? first;
          final secondName = names[second] ?? second;
          return firstName.toLowerCase().compareTo(secondName.toLowerCase());
        });
    return ids.map((id) {
      final matching = tasks
          .where(
            (todo) =>
                (todo.categoryId ?? todo.category.name) == id &&
                todo.status != TodoStatus.cancelled,
          )
          .toList();
      return ProductivityProgress(
        id: id,
        label: names[id] ?? id,
        completed: matching
            .where((todo) => todo.status == TodoStatus.completed)
            .length,
        total: matching.length,
      );
    }).toList();
  }

  List<ProductivityProgress> _projectProgress(
    List<Todo> tasks,
    Iterable<TodoProject> projects,
  ) {
    final knownIds = <String>{};
    final result = <ProductivityProgress>[];
    for (final project in projects) {
      knownIds.add(project.id);
      final matching = tasks
          .where(
            (todo) =>
                todo.projectId == project.id &&
                todo.status != TodoStatus.cancelled,
          )
          .toList();
      result.add(
        ProductivityProgress(
          id: project.id,
          label: project.name,
          completed: matching
              .where((todo) => todo.status == TodoStatus.completed)
              .length,
          total: matching.length,
        ),
      );
    }
    final unlistedIds =
        tasks
            .where(
              (todo) =>
                  todo.projectId != null &&
                  !knownIds.contains(todo.projectId) &&
                  todo.status != TodoStatus.cancelled,
            )
            .map((todo) => todo.projectId!)
            .toSet()
            .toList()
          ..sort();
    for (final id in unlistedIds) {
      final matching = tasks.where((todo) => todo.projectId == id).toList();
      result.add(
        ProductivityProgress(
          id: id,
          label: id,
          completed: matching
              .where((todo) => todo.status == TodoStatus.completed)
              .length,
          total: matching
              .where((todo) => todo.status != TodoStatus.cancelled)
              .length,
        ),
      );
    }
    result.sort(
      (first, second) =>
          first.label.toLowerCase().compareTo(second.label.toLowerCase()),
    );
    return result;
  }

  List<ProductivityChartPoint> _focusBuckets(
    ProductivityDateRange range,
    List<FocusSessionRecord> sessions,
  ) {
    final counts = <DateTime, Duration>{};
    for (final session in sessions) {
      final day = _dateOnly(session.completedAt);
      counts.update(
        day,
        (duration) => duration + session.duration,
        ifAbsent: () => session.duration,
      );
    }
    final points = <ProductivityChartPoint>[];
    var date = range.start;
    while (!date.isAfter(range.end)) {
      final minutes = (counts[date] ?? Duration.zero).inMinutes;
      points.add(
        ProductivityChartPoint(
          label: '${date.month}/${date.day}',
          value: minutes.toDouble(),
          detail: '$minutes min',
        ),
      );
      date = _nextDate(date);
    }
    return points;
  }

  List<ProductivityChartPoint> _weekdayAverages(
    ProductivityDateRange range,
    Map<DateTime, int> counts,
  ) {
    final dayCounts = List<int>.filled(7, 0);
    final totals = List<int>.filled(7, 0);
    var date = range.start;
    while (!date.isAfter(range.end)) {
      final index = date.weekday - 1;
      dayCounts[index]++;
      totals[index] += counts[date] ?? 0;
      date = _nextDate(date);
    }
    return [
      for (var index = 0; index < 7; index++)
        if (totals[index] > 0)
          ProductivityChartPoint(
            label: _weekdayLabel(index + 1),
            value: totals[index] / dayCounts[index],
            detail:
                '${(totals[index] / dayCounts[index]).toStringAsFixed(1)} per day',
          ),
    ]..sort((first, second) {
      final byAverage = second.value.compareTo(first.value);
      return byAverage != 0
          ? byAverage
          : _weekdayIndex(first.label).compareTo(_weekdayIndex(second.label));
    });
  }

  int _productiveStreak(DateTime today, List<DateTime> completionDates) {
    final completedDays = completionDates.toSet();
    var date = completedDays.contains(today) ? today : _previousDate(today);
    var streak = 0;
    while (completedDays.contains(date)) {
      streak++;
      date = _previousDate(date);
    }
    return streak;
  }

  DateTime _weekStart(DateTime value) =>
      DateTime(value.year, value.month, value.day - value.weekday + 1);

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  DateTime _nextDate(DateTime value) =>
      DateTime(value.year, value.month, value.day + 1);

  DateTime _previousDate(DateTime value) =>
      DateTime(value.year, value.month, value.day - 1);

  String _weekdayLabel(int day) => switch (day) {
    DateTime.monday => 'Mon',
    DateTime.tuesday => 'Tue',
    DateTime.wednesday => 'Wed',
    DateTime.thursday => 'Thu',
    DateTime.friday => 'Fri',
    DateTime.saturday => 'Sat',
    _ => 'Sun',
  };

  int _weekdayIndex(String label) => switch (label) {
    'Mon' => 1,
    'Tue' => 2,
    'Wed' => 3,
    'Thu' => 4,
    'Fri' => 5,
    'Sat' => 6,
    _ => 7,
  };

  String _monthLabel(int month) => switch (month) {
    1 => 'Jan',
    2 => 'Feb',
    3 => 'Mar',
    4 => 'Apr',
    5 => 'May',
    6 => 'Jun',
    7 => 'Jul',
    8 => 'Aug',
    9 => 'Sep',
    10 => 'Oct',
    11 => 'Nov',
    _ => 'Dec',
  };
}
