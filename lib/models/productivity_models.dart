enum FocusPhase { focus, shortBreak, longBreak, breakPostponement }

enum ProductivityTimerState { idle, running, paused, completed }

class FocusSessionRecord {
  const FocusSessionRecord({
    required this.taskId,
    required this.completedAt,
    required this.duration,
  });

  final String? taskId;
  final DateTime completedAt;
  final Duration duration;
}

class TaskTimeRecord {
  const TaskTimeRecord({
    required this.taskId,
    required this.startedAt,
    required this.stoppedAt,
    required this.duration,
  });

  final String taskId;
  final DateTime startedAt;
  final DateTime stoppedAt;
  final Duration duration;
}

class DailyTaskPlan {
  DailyTaskPlan({
    required this.date,
    Iterable<String> taskIds = const [],
    this.dailyGoal = 0,
  }) : taskIds = Set.unmodifiable(taskIds);

  final DateTime date;
  final Set<String> taskIds;
  final int dailyGoal;

  DailyTaskPlan copyWith({
    Iterable<String>? taskIds,
    int? dailyGoal,
  }) => DailyTaskPlan(
    date: date,
    taskIds: taskIds ?? this.taskIds,
    dailyGoal: dailyGoal ?? this.dailyGoal,
  );
}

class ProductivityMetrics {
  const ProductivityMetrics({
    required this.dailyCompletedTasks,
    required this.weeklyCompletedTasks,
    required this.monthlyCompletedTasks,
    required this.focusSessionsCompleted,
    required this.totalFocusTime,
    required this.averageTaskCompletionTime,
    required this.productiveDayStreak,
    required this.dailyGoalStreak,
    required this.weeklyGoalAchieved,
  });

  final int dailyCompletedTasks;
  final int weeklyCompletedTasks;
  final int monthlyCompletedTasks;
  final int focusSessionsCompleted;
  final Duration totalFocusTime;
  final Duration averageTaskCompletionTime;
  final int productiveDayStreak;
  final int dailyGoalStreak;
  final bool weeklyGoalAchieved;
}
