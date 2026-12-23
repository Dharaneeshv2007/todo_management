import 'package:flutter_test/flutter_test.dart';
import 'package:todo_mvp/models/productivity_models.dart';
import 'package:todo_mvp/models/todo.dart';
import 'package:todo_mvp/models/todo_category.dart';
import 'package:todo_mvp/models/todo_priority.dart';
import 'package:todo_mvp/models/todo_status.dart';
import 'package:todo_mvp/services/productivity_service.dart';

Todo _task({
  required String id,
  required DateTime completedAt,
  Duration? estimate,
}) => Todo(
  id: id,
  title: id,
  description: '',
  status: TodoStatus.completed,
  priority: TodoPriority.medium,
  category: TodoCategory.general,
  estimatedDuration: estimate,
  actualCompletedAt: completedAt,
  lastModified: completedAt,
);

void main() {
  group('ProductivityService focus timer', () {
    late DateTime now;
    late ProductivityService service;

    setUp(() {
      now = DateTime(2026, 12, 22, 9);
      service = ProductivityService(
        clock: () => now,
        startTicker: false,
        focusDuration: const Duration(minutes: 25),
        shortBreakDuration: const Duration(minutes: 5),
        longBreakDuration: const Duration(minutes: 15),
      );
    });

    tearDown(() => service.dispose());

    test('calculates focus remaining time and records task association', () {
      expect(service.focusDuration, const Duration(minutes: 25));
      expect(service.shortBreakDuration, const Duration(minutes: 5));
      expect(service.longBreakDuration, const Duration(minutes: 15));
      service.startFocus(taskId: 'task-1');
      now = now.add(const Duration(minutes: 7, seconds: 30));
      service.refresh();

      expect(service.focusRemaining, const Duration(minutes: 17, seconds: 30));
      expect(service.focusState, ProductivityTimerState.running);

      now = now.add(const Duration(minutes: 17, seconds: 30));
      service.refresh();

      expect(service.focusState, ProductivityTimerState.completed);
      expect(service.breakSuggested, isTrue);
      expect(service.completedFocusSessionCount, 1);
      expect(service.focusSessions.single.taskId, 'task-1');
      expect(service.totalFocusTime, const Duration(minutes: 25));
      expect(service.suggestedBreakDuration, const Duration(minutes: 5));
    });

    test(
      'pause and resume exclude paused time; custom duration is supported',
      () {
        service.startFocus(
          taskId: 'task-2',
          duration: const Duration(minutes: 2),
        );
        now = now.add(const Duration(seconds: 30));
        service.pauseFocus();
        expect(service.focusRemaining, const Duration(seconds: 90));

        now = now.add(const Duration(minutes: 10));
        service.resumeFocus();
        now = now.add(const Duration(seconds: 90));
        service.refresh();

        expect(service.focusState, ProductivityTimerState.completed);
        expect(
          service.focusSessions.single.duration,
          const Duration(minutes: 2),
        );
      },
    );

    test('break skip and postpone behave as explicit user actions', () {
      service.startFocus(duration: const Duration(seconds: 1));
      now = now.add(const Duration(seconds: 1));
      service.refresh();
      service.postponeBreak(const Duration(seconds: 10));

      expect(service.focusPhase, FocusPhase.breakPostponement);
      expect(service.focusState, ProductivityTimerState.running);
      now = now.add(const Duration(seconds: 10));
      service.refresh();
      expect(service.breakSuggested, isTrue);

      service.skipBreak();
      expect(service.focusState, ProductivityTimerState.idle);
      expect(service.breakSuggested, isFalse);
    });

    test('suggests a long break after four completed focus sessions', () {
      for (var session = 0; session < 4; session++) {
        service.startFocus(duration: const Duration(seconds: 1));
        now = now.add(const Duration(seconds: 1));
        service.refresh();
        service.skipBreak();
      }

      expect(service.completedFocusSessionCount, 4);
      expect(service.suggestedBreakDuration, const Duration(minutes: 15));
    });
  });

  group('ProductivityService time tracking', () {
    test('pauses, resumes, records time and compares estimates', () {
      var now = DateTime(2026, 12, 22, 10);
      final service = ProductivityService(clock: () => now, startTicker: false);
      final task = _task(
        id: 'timed',
        completedAt: now,
        estimate: const Duration(minutes: 1),
      );
      service.startTaskTimer(task.id);
      now = now.add(const Duration(seconds: 40));
      service.pauseTaskTimer();
      now = now.add(const Duration(minutes: 4));
      service.resumeTaskTimer();
      now = now.add(const Duration(seconds: 50));
      final record = service.stopTaskTimer();

      expect(record!.duration, const Duration(seconds: 90));
      expect(service.timeSpentOnTask(task.id), const Duration(seconds: 90));
      expect(
        service.compareEstimateWithActual(task),
        const Duration(seconds: 30),
      );
      expect(service.taskTimeRecords, hasLength(1));
      service.dispose();
    });

    test('global pause freezes both running timers', () {
      var now = DateTime(2026, 12, 22, 10);
      final service = ProductivityService(clock: () => now, startTicker: false);
      service.startFocus(duration: const Duration(minutes: 2));
      service.startTaskTimer('task');
      now = now.add(const Duration(seconds: 30));
      service.pauseTimers();
      final focusRemaining = service.focusRemaining;
      final taskElapsed = service.taskTimerElapsed;
      now = now.add(const Duration(hours: 1));
      service.refresh();

      expect(service.focusState, ProductivityTimerState.paused);
      expect(service.focusRemaining, focusRemaining);
      expect(service.taskTimerState, ProductivityTimerState.paused);
      expect(service.taskTimerElapsed, taskElapsed);
      service.dispose();
    });
  });

  group('ProductivityService plans and metrics', () {
    test('tracks daily plans and unfinished task completion percentage', () {
      final today = DateTime(2026, 12, 22);
      final completed = _task(id: 'done', completedAt: today);
      final pending = Todo(
        id: 'pending',
        title: 'pending',
        description: '',
        priority: TodoPriority.low,
        category: TodoCategory.general,
      );
      final service = ProductivityService(
        clock: () => today,
        startTicker: false,
      );
      service
        ..setDailyPlanTask(completed.id, true)
        ..setDailyPlanTask(pending.id, true)
        ..setDailyPlanGoal(2);

      expect(service.dailyPlanCompletion([completed, pending]), 0.5);
      expect(service.unfinishedPlannedTasks([completed, pending]), [pending]);
      expect(service.dailyPlan().dailyGoal, 2);
      service.dispose();
    });

    test('daily plans exclude archived and cancelled tasks', () {
      final today = DateTime(2026, 12, 22);
      final completed = _task(id: 'completed', completedAt: today);
      final archived = _task(
        id: 'archived',
        completedAt: today,
      ).copyWith(isArchived: true);
      final cancelled = Todo(
        id: 'cancelled',
        title: 'Cancelled',
        description: '',
        status: TodoStatus.cancelled,
        priority: TodoPriority.low,
        category: TodoCategory.general,
      );
      final pending = Todo(
        id: 'pending',
        title: 'Pending',
        description: '',
        priority: TodoPriority.low,
        category: TodoCategory.general,
      );
      final service = ProductivityService(
        clock: () => today,
        startTicker: false,
      );
      for (final task in [completed, archived, cancelled, pending]) {
        service.setDailyPlanTask(task.id, true);
      }

      expect(
        service.dailyPlanCompletion([completed, archived, cancelled, pending]),
        0.5,
      );
      expect(
        service.unfinishedPlannedTasks([
          completed,
          archived,
          cancelled,
          pending,
        ]),
        [pending],
      );
      service.dispose();
    });

    test('calculates day, Monday-based week, month, goals and streaks', () {
      final today = DateTime(2026, 12, 23);
      final tasks = [
        _task(id: 'today', completedAt: today),
        _task(id: 'yesterday', completedAt: DateTime(2026, 12, 22)),
        _task(id: 'monday', completedAt: DateTime(2026, 12, 21)),
        _task(id: 'last-week', completedAt: DateTime(2026, 12, 18)),
        _task(id: 'last-month', completedAt: DateTime(2026, 11, 30)),
      ];
      final service = ProductivityService(
        clock: () => today,
        startTicker: false,
      );
      service
        ..setDailyGoal(1, date: DateTime(2026, 12, 21))
        ..setDailyGoal(1, date: DateTime(2026, 12, 22))
        ..setDailyGoal(1, date: today)
        ..setWeeklyGoal(3);

      final metrics = service.metrics(tasks);

      expect(metrics.dailyCompletedTasks, 1);
      expect(metrics.weeklyCompletedTasks, 3);
      expect(metrics.monthlyCompletedTasks, 4);
      expect(metrics.productiveDayStreak, 3);
      expect(metrics.dailyGoalStreak, 3);
      expect(metrics.weeklyGoalAchieved, isTrue);
      service.dispose();
    });

    test('does not infer a completion date from task modification time', () {
      final today = DateTime(2026, 12, 23);
      final completedWithoutDate = Todo(
        id: 'missing-completion-date',
        title: 'Completed task without a recorded date',
        description: '',
        status: TodoStatus.completed,
        priority: TodoPriority.medium,
        category: TodoCategory.general,
        lastModified: today,
      );
      final service = ProductivityService(
        clock: () => today,
        startTicker: false,
      );

      final metrics = service.metrics([completedWithoutDate]);

      expect(metrics.dailyCompletedTasks, 0);
      expect(metrics.weeklyCompletedTasks, 0);
      expect(metrics.monthlyCompletedTasks, 0);
      expect(metrics.productiveDayStreak, 0);
      service.dispose();
    });

    test('metrics report focus totals and average recorded task time', () {
      var now = DateTime(2026, 12, 22, 10);
      final service = ProductivityService(clock: () => now, startTicker: false);
      final tasks = [
        _task(id: 'one', completedAt: now),
        _task(id: 'two', completedAt: now),
      ];

      service.startFocus(duration: const Duration(minutes: 1));
      now = now.add(const Duration(minutes: 1));
      service.refresh();
      for (final task in tasks) {
        service.startTaskTimer(task.id);
        now = now.add(Duration(minutes: task.id == 'one' ? 10 : 20));
        service.stopTaskTimer();
      }

      final metrics = service.metrics(tasks);
      expect(metrics.focusSessionsCompleted, 1);
      expect(metrics.totalFocusTime, const Duration(minutes: 1));
      expect(metrics.averageTaskCompletionTime, const Duration(minutes: 15));
      service.dispose();
    });
  });
}
