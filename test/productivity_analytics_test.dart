import 'package:flutter_test/flutter_test.dart';
import 'package:todo_mvp/models/productivity_analytics.dart';
import 'package:todo_mvp/models/productivity_models.dart';
import 'package:todo_mvp/models/task_category.dart';
import 'package:todo_mvp/models/todo.dart';
import 'package:todo_mvp/models/todo_category.dart';
import 'package:todo_mvp/models/todo_priority.dart';
import 'package:todo_mvp/models/todo_project.dart';
import 'package:todo_mvp/models/todo_status.dart';
import 'package:todo_mvp/services/productivity_analytics_service.dart';

Todo _task({
  required String id,
  TodoStatus status = TodoStatus.notStarted,
  TodoPriority priority = TodoPriority.medium,
  DateTime? dueDate,
  DateTime? completedAt,
  DateTime? lastModified,
  bool archived = false,
  String? projectId,
  String? categoryId,
  Duration? estimate,
}) => Todo(
  id: id,
  title: id,
  description: '',
  status: status,
  priority: priority,
  category: TodoCategory.general,
  categoryId: categoryId,
  dueDate: dueDate,
  actualCompletedAt: completedAt,
  lastModified: lastModified ?? DateTime(2026, 12, 23),
  isArchived: archived,
  projectId: projectId,
  estimatedDuration: estimate,
);

void main() {
  const service = ProductivityAnalyticsService();
  final now = DateTime(2026, 12, 23, 10);
  final weekRange = ProductivityDateRange.forPreset(
    ProductivityRangePreset.thisWeek,
    now,
  );

  test('date presets and custom ranges use inclusive calendar dates', () {
    expect(
      ProductivityDateRange.forPreset(
        ProductivityRangePreset.today,
        now,
      ).dayCount,
      1,
    );
    final week = ProductivityDateRange.forPreset(
      ProductivityRangePreset.thisWeek,
      now,
    );
    expect(week.start, DateTime(2026, 12, 21));
    expect(week.end, DateTime(2026, 12, 27));
    expect(week.dayCount, 7);
    final month = ProductivityDateRange.forPreset(
      ProductivityRangePreset.thisMonth,
      now,
    );
    expect(month.start, DateTime(2026, 12, 1));
    expect(month.end, DateTime(2026, 12, 31));
    final custom = ProductivityDateRange(
      start: DateTime(2026, 12, 22, 15),
      end: DateTime(2026, 12, 23, 8),
    );
    expect(custom.dayCount, 2);
    expect(custom.contains(DateTime(2026, 12, 23, 23, 59)), isTrue);
    expect(
      () => ProductivityDateRange(
        start: DateTime(2026, 12, 24),
        end: DateTime(2026, 12, 23),
      ),
      throwsArgumentError,
    );
  });

  test('active statistics exclude archived and trashed tasks', () {
    final completed = _task(
      id: 'completed',
      status: TodoStatus.completed,
      completedAt: now,
      dueDate: DateTime(2026, 12, 23),
    );
    final pending = _task(
      id: 'pending',
      priority: TodoPriority.high,
      dueDate: DateTime(2026, 12, 23),
    );
    final inProgress = _task(
      id: 'in-progress',
      status: TodoStatus.inProgress,
      priority: TodoPriority.critical,
      dueDate: DateTime(2026, 12, 25),
    );
    final onHold = _task(
      id: 'on-hold',
      status: TodoStatus.onHold,
      dueDate: DateTime(2026, 12, 22),
    );
    final cancelled = _task(
      id: 'cancelled',
      status: TodoStatus.cancelled,
      dueDate: DateTime(2026, 12, 22),
    );
    final archived = _task(
      id: 'archived',
      archived: true,
      dueDate: DateTime(2026, 12, 23),
      priority: TodoPriority.high,
    );
    final trashed = _task(id: 'trashed', priority: TodoPriority.critical);

    final result = service.analyze(
      todos: [
        completed,
        pending,
        inProgress,
        onHold,
        cancelled,
        archived,
        trashed,
      ],
      trashedTodos: [trashed],
      range: weekRange,
      now: now,
    );

    expect(result.stats.totalTasks, 5);
    expect(result.stats.completedTasks, 1);
    expect(result.stats.completedToday, 1);
    expect(result.stats.completedThisWeek, 1);
    expect(result.stats.completedThisMonth, 1);
    expect(result.stats.pendingTasks, 2);
    expect(result.stats.inProgressTasks, 1);
    expect(result.stats.overdueTasks, 1);
    expect(result.stats.dueTodayTasks, 1);
    expect(result.stats.upcomingTasks, 1);
    expect(result.stats.highPriorityTasks, 2);
    expect(result.stats.criticalPriorityTasks, 1);
    expect(result.stats.archivedTasks, 1);
    expect(result.stats.cancelledTasks, 1);
    expect(result.stats.unfinishedTasks, 3);
    expect(result.stats.completionRate, 0.25);
  });

  test(
    'historical completions require actual dates and retain archived history',
    () {
      final missingActualDate = _task(
        id: 'missing-date',
        status: TodoStatus.completed,
        lastModified: now,
      );
      final archived = _task(
        id: 'archived-completion',
        status: TodoStatus.completed,
        completedAt: now,
        archived: true,
      );
      final trashed = _task(
        id: 'trashed-completion',
        status: TodoStatus.completed,
        completedAt: now,
      );
      final outsideRange = _task(
        id: 'outside',
        status: TodoStatus.completed,
        completedAt: DateTime(2026, 12, 28),
      );
      final range = ProductivityDateRange(
        start: DateTime(2026, 12, 23),
        end: DateTime(2026, 12, 23),
      );

      final result = service.analyze(
        todos: [missingActualDate, archived, trashed, outsideRange],
        trashedTodos: [trashed],
        range: range,
        now: now,
      );

      expect(result.completionsInRange, 2);
      expect(result.dailyCompletion.single.value, 2);
      expect(result.stats.completedTasks, 2);
      expect(result.stats.archivedTasks, 1);
      expect(result.stats.completedToday, 2);
    },
  );

  test(
    'daily, weekly, monthly trends, comparison and streak use completion dates',
    () {
      final completed = [
        _task(
          id: 'monday-one',
          status: TodoStatus.completed,
          completedAt: DateTime(2026, 12, 21, 9),
        ),
        _task(
          id: 'monday-two',
          status: TodoStatus.completed,
          completedAt: DateTime(2026, 12, 21, 15),
        ),
        _task(
          id: 'tuesday',
          status: TodoStatus.completed,
          completedAt: DateTime(2026, 12, 22),
        ),
        _task(
          id: 'previous-one',
          status: TodoStatus.completed,
          completedAt: DateTime(2026, 12, 18),
        ),
        _task(
          id: 'previous-two',
          status: TodoStatus.completed,
          completedAt: DateTime(2026, 12, 14),
        ),
      ];

      final result = service.analyze(
        todos: completed,
        range: weekRange,
        now: now,
      );

      expect(result.completionsInRange, 3);
      expect(result.dailyCompletion, hasLength(7));
      expect(result.weeklyCompletion, hasLength(7));
      expect(result.monthlyTrend, hasLength(12));
      expect(result.weekComparison.currentWeek, 3);
      expect(result.weekComparison.previousWeek, 2);
      expect(result.weekComparison.difference, 1);
      expect(result.weekComparison.percentChange, 50);
      expect(result.monthlyTrend.last.value, 5);
      expect(result.mostProductiveWeekdays.first.label, 'Mon');
      expect(result.mostProductiveWeekdays.first.value, 2);
      expect(result.productiveDayStreak, 2);
    },
  );

  test(
    'project/category progress, focus time, estimates, and priority totals',
    () {
      final tasks = [
        _task(
          id: 'done',
          status: TodoStatus.completed,
          priority: TodoPriority.medium,
          completedAt: now,
          projectId: 'project',
          categoryId: 'work',
          estimate: const Duration(hours: 1),
        ),
        _task(
          id: 'pending',
          priority: TodoPriority.low,
          projectId: 'project',
          categoryId: 'work',
        ),
        _task(
          id: 'cancelled',
          status: TodoStatus.cancelled,
          priority: TodoPriority.high,
          projectId: 'project',
          categoryId: 'work',
        ),
        _task(id: 'archived', archived: true, categoryId: 'personal'),
      ];
      final projects = [
        TodoProject(
          id: 'project',
          name: 'Roadmap',
          description: '',
          colorValue: 0xFF000000,
          iconCodePoint: 0xe8b8,
        ),
      ];
      final focus = [
        FocusSessionRecord(
          taskId: 'done',
          completedAt: now,
          duration: const Duration(minutes: 25),
        ),
        FocusSessionRecord(
          taskId: 'done',
          completedAt: DateTime(2026, 12, 28),
          duration: const Duration(minutes: 10),
        ),
      ];
      final taskTimes = [
        TaskTimeRecord(
          taskId: 'done',
          startedAt: now,
          stoppedAt: now,
          duration: const Duration(minutes: 50),
        ),
        TaskTimeRecord(
          taskId: 'done',
          startedAt: DateTime(2026, 12, 28),
          stoppedAt: DateTime(2026, 12, 28),
          duration: const Duration(minutes: 25),
        ),
        TaskTimeRecord(
          taskId: 'pending',
          startedAt: now,
          stoppedAt: now,
          duration: const Duration(minutes: 15),
        ),
      ];

      final result = service.analyze(
        todos: tasks,
        projects: projects,
        categories: TaskCategory.predefined,
        focusSessions: focus,
        taskTimeRecords: taskTimes,
        range: weekRange,
        now: now,
      );

      final work = result.categoryProgress.singleWhere(
        (item) => item.id == 'work',
      );
      expect(work.completed, 1);
      expect(work.total, 2);
      final project = result.projectProgress.single;
      expect(project.label, 'Roadmap');
      expect(project.progress, 0.5);
      expect(result.priorityDistribution[TodoPriority.high], 1);
      expect(result.priorityDistribution[TodoPriority.low], 1);
      expect(result.focusTimeInRange, const Duration(minutes: 25));
      expect(result.taskTimeInRange, const Duration(minutes: 65));
      expect(result.estimatedTimeForCompletedTasks, const Duration(hours: 1));
      expect(result.actualTimeForCompletedTasks, const Duration(minutes: 75));
      expect(
        result.focusTimeByDay.firstWhere((point) => point.value > 0).value,
        25,
      );
    },
  );

  test('empty datasets produce safe zero values', () {
    final result = service.analyze(todos: const [], range: weekRange, now: now);

    expect(result.stats.totalTasks, 0);
    expect(result.stats.completionRate, 0);
    expect(result.stats.unfinishedTasks, 0);
    expect(result.completionsInRange, 0);
    expect(result.mostProductiveWeekdays, isEmpty);
    expect(result.focusTimeInRange, Duration.zero);
    expect(result.weekComparison.percentChange, 0);
    expect(result.dailyCompletion.every((point) => point.value == 0), isTrue);
  });
}
