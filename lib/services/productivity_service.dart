import 'dart:async';

import '../models/productivity_models.dart';
import '../models/todo.dart';
import '../models/todo_status.dart';

class ProductivityService {
  ProductivityService({
    DateTime Function()? clock,
    this.focusDuration = const Duration(minutes: 25),
    this.shortBreakDuration = const Duration(minutes: 5),
    this.longBreakDuration = const Duration(minutes: 15),
    this.focusesBeforeLongBreak = 4,
    bool startTicker = true,
  }) : _clock = clock ?? DateTime.now,
       _tickerEnabled = startTicker {
    if (focusDuration <= Duration.zero ||
        shortBreakDuration <= Duration.zero ||
        longBreakDuration <= Duration.zero ||
        focusesBeforeLongBreak < 1) {
      throw ArgumentError('Timer durations and focus cycle must be positive.');
    }
  }

  final DateTime Function() _clock;
  final bool _tickerEnabled;
  final Duration focusDuration;
  final Duration shortBreakDuration;
  final Duration longBreakDuration;
  final int focusesBeforeLongBreak;
  final List<FocusSessionRecord> _focusSessions = [];
  final List<TaskTimeRecord> _taskTimeRecords = [];
  final Map<String, Duration> _taskDurations = {};
  final Map<String, DailyTaskPlan> _dailyPlans = {};
  final Map<DateTime, int> _dailyGoals = {};
  int _weeklyTaskGoal = 0;
  Timer? _ticker;
  void Function()? onChanged;

  ProductivityTimerState focusState = ProductivityTimerState.idle;
  FocusPhase focusPhase = FocusPhase.focus;
  Duration focusRemaining = const Duration(minutes: 25);
  Duration _focusConfiguredDuration = const Duration(minutes: 25);
  DateTime? _focusDeadline;
  String? focusTaskId;
  int _completedFocusCount = 0;
  ProductivityTimerState taskTimerState = ProductivityTimerState.idle;
  String? taskTimerTaskId;
  DateTime? _taskStartedAt;
  DateTime? _taskDeadline;
  Duration _taskElapsedBeforeSegment = Duration.zero;
  Duration taskTimerElapsed = Duration.zero;

  List<FocusSessionRecord> get focusSessions =>
      List.unmodifiable(_focusSessions);
  List<TaskTimeRecord> get taskTimeRecords =>
      List.unmodifiable(_taskTimeRecords);
  int get completedFocusSessionCount => _focusSessions.length;
  Duration get totalFocusTime => _focusSessions.fold(
    Duration.zero,
    (total, session) => total + session.duration,
  );
  Duration get suggestedBreakDuration =>
      _completedFocusCount > 0 &&
          _completedFocusCount % focusesBeforeLongBreak == 0
      ? longBreakDuration
      : shortBreakDuration;
  bool get breakSuggested =>
      focusState == ProductivityTimerState.completed && _breakReady;
  bool _breakReady = false;

  void startFocus({String? taskId, Duration? duration}) {
    _ensureNotRunning();
    final selectedDuration = duration ?? focusDuration;
    if (selectedDuration <= Duration.zero) {
      throw ArgumentError.value(
        duration,
        'duration',
        'Duration must be positive.',
      );
    }
    focusPhase = FocusPhase.focus;
    _breakReady = false;
    _focusConfiguredDuration = selectedDuration;
    focusRemaining = selectedDuration;
    focusTaskId = taskId;
    focusState = ProductivityTimerState.running;
    _focusDeadline = _clock().add(focusRemaining);
    _ensureTicker();
    onChanged?.call();
  }

  void startBreak({bool long = false}) {
    _ensureNotRunning();
    focusPhase = long ? FocusPhase.longBreak : FocusPhase.shortBreak;
    _breakReady = false;
    _focusConfiguredDuration = long ? longBreakDuration : shortBreakDuration;
    focusRemaining = _focusConfiguredDuration;
    focusTaskId = null;
    focusState = ProductivityTimerState.running;
    _focusDeadline = _clock().add(focusRemaining);
    _ensureTicker();
    onChanged?.call();
  }

  void pauseFocus() {
    if (focusState != ProductivityTimerState.running) return;
    refresh(emit: false);
    if (focusState == ProductivityTimerState.completed) return;
    focusState = ProductivityTimerState.paused;
    _focusDeadline = null;
    _stopTickerIfIdle();
    onChanged?.call();
  }

  void resumeFocus() {
    if (focusState != ProductivityTimerState.paused) return;
    focusState = ProductivityTimerState.running;
    _focusDeadline = _clock().add(focusRemaining);
    _ensureTicker();
    onChanged?.call();
  }

  void resetFocus() {
    focusState = ProductivityTimerState.idle;
    focusPhase = FocusPhase.focus;
    focusRemaining = _focusConfiguredDuration;
    _focusDeadline = null;
    focusTaskId = null;
    _stopTickerIfIdle();
    onChanged?.call();
  }

  void skipBreak() {
    if (!breakSuggested) {
      return;
    }
    resetFocus();
  }

  void postponeBreak([Duration delay = const Duration(minutes: 5)]) {
    if (!breakSuggested) return;
    if (delay <= Duration.zero) {
      throw ArgumentError.value(
        delay,
        'delay',
        'Postpone delay must be positive.',
      );
    }
    focusPhase = FocusPhase.breakPostponement;
    focusRemaining = delay;
    _focusConfiguredDuration = delay;
    focusState = ProductivityTimerState.running;
    _focusDeadline = _clock().add(delay);
    _ensureTicker();
    onChanged?.call();
  }

  void startTaskTimer(String taskId) {
    if (taskId.trim().isEmpty) {
      throw ArgumentError.value(taskId, 'taskId', 'Task ID cannot be empty.');
    }
    if (taskTimerState == ProductivityTimerState.running) {
      throw StateError('Stop or pause the running task timer first.');
    }
    if (taskTimerState == ProductivityTimerState.paused) {
      throw StateError('Resume or stop the paused task timer first.');
    }
    taskTimerTaskId = taskId;
    taskTimerElapsed = Duration.zero;
    _taskElapsedBeforeSegment = Duration.zero;
    _taskStartedAt = _clock();
    _taskDeadline = _clock();
    taskTimerState = ProductivityTimerState.running;
    _ensureTicker();
    onChanged?.call();
  }

  void pauseTaskTimer() {
    if (taskTimerState != ProductivityTimerState.running) return;
    refresh(emit: false);
    taskTimerState = ProductivityTimerState.paused;
    _taskDeadline = null;
    _taskElapsedBeforeSegment = taskTimerElapsed;
    _stopTickerIfIdle();
    onChanged?.call();
  }

  void resumeTaskTimer() {
    if (taskTimerState != ProductivityTimerState.paused) return;
    taskTimerState = ProductivityTimerState.running;
    _taskDeadline = _clock().add(Duration.zero);
    _ensureTicker();
    onChanged?.call();
  }

  TaskTimeRecord? stopTaskTimer() {
    if (taskTimerState == ProductivityTimerState.idle) return null;
    if (taskTimerState == ProductivityTimerState.running) {
      refresh(emit: false);
    }
    final taskId = taskTimerTaskId!;
    final startedAt = _taskStartedAt!;
    final stoppedAt = _clock();
    final duration = taskTimerElapsed;
    final record = TaskTimeRecord(
      taskId: taskId,
      startedAt: startedAt,
      stoppedAt: stoppedAt,
      duration: duration,
    );
    _taskTimeRecords.add(record);
    _taskDurations.update(
      taskId,
      (existing) => existing + duration,
      ifAbsent: () => duration,
    );
    taskTimerState = ProductivityTimerState.idle;
    taskTimerTaskId = null;
    _taskStartedAt = null;
    _taskDeadline = null;
    _taskElapsedBeforeSegment = Duration.zero;
    taskTimerElapsed = Duration.zero;
    _stopTickerIfIdle();
    onChanged?.call();
    return record;
  }

  Duration timeSpentOnTask(String taskId) =>
      _taskDurations[taskId] ?? Duration.zero;

  Duration? compareEstimateWithActual(Todo task) {
    if (task.estimatedDuration == null) return null;
    return timeSpentOnTask(task.id) - task.estimatedDuration!;
  }

  void pauseTimers() {
    pauseFocus();
    pauseTaskTimer();
  }

  void refresh({bool emit = true}) {
    var changed = false;
    if (focusState == ProductivityTimerState.running &&
        _focusDeadline != null) {
      final remaining = _focusDeadline!.difference(_clock());
      focusRemaining = remaining.isNegative ? Duration.zero : remaining;
      changed = true;
      if (focusRemaining == Duration.zero) {
        focusState = ProductivityTimerState.completed;
        _focusDeadline = null;
        if (focusPhase == FocusPhase.focus) {
          _completedFocusCount++;
          _breakReady = true;
          _focusSessions.add(
            FocusSessionRecord(
              taskId: focusTaskId,
              completedAt: _clock(),
              duration: _focusConfiguredDuration,
            ),
          );
        } else if (focusPhase == FocusPhase.breakPostponement) {
          focusPhase = _completedFocusCount % focusesBeforeLongBreak == 0
              ? FocusPhase.longBreak
              : FocusPhase.shortBreak;
        }
      }
    }
    if (taskTimerState == ProductivityTimerState.running &&
        _taskDeadline != null) {
      taskTimerElapsed =
          _taskElapsedBeforeSegment + _clock().difference(_taskDeadline!);
      if (taskTimerElapsed.isNegative) taskTimerElapsed = Duration.zero;
      changed = true;
    }
    _stopTickerIfIdle();
    if (changed && emit) onChanged?.call();
  }

  DailyTaskPlan dailyPlan([DateTime? date]) {
    final day = _dateOnly(date ?? _clock());
    return _dailyPlans[_dateKey(day)] ?? DailyTaskPlan(date: day);
  }

  void setDailyPlanTask(String taskId, bool selected, {DateTime? date}) {
    final plan = dailyPlan(date);
    final tasks = {...plan.taskIds};
    if (selected) {
      tasks.add(taskId);
    } else {
      tasks.remove(taskId);
    }
    _dailyPlans[_dateKey(plan.date)] = plan.copyWith(taskIds: tasks);
    onChanged?.call();
  }

  void setDailyPlanGoal(int target, {DateTime? date}) {
    if (target < 0) throw ArgumentError.value(target, 'target');
    final plan = dailyPlan(date);
    _dailyPlans[_dateKey(plan.date)] = plan.copyWith(dailyGoal: target);
    setDailyGoal(target, date: plan.date);
  }

  void setDailyGoal(int target, {DateTime? date}) {
    if (target < 0) throw ArgumentError.value(target, 'target');
    _dailyGoals[_dateOnly(date ?? _clock())] = target;
    onChanged?.call();
  }

  int dailyGoal([DateTime? date]) =>
      _dailyGoals[_dateOnly(date ?? _clock())] ?? 0;

  void setWeeklyGoal(int target) {
    if (target < 0) throw ArgumentError.value(target, 'target');
    _weeklyTaskGoal = target;
    onChanged?.call();
  }

  int get weeklyGoal => _weeklyTaskGoal;

  List<Todo> unfinishedPlannedTasks(Iterable<Todo> todos, {DateTime? date}) {
    final plan = dailyPlan(date);
    return todos
        .where(
          (task) =>
              plan.taskIds.contains(task.id) &&
              !task.isArchived &&
              task.status != TodoStatus.completed &&
              task.status != TodoStatus.cancelled,
        )
        .toList();
  }

  double dailyPlanCompletion(Iterable<Todo> todos, {DateTime? date}) {
    final plan = dailyPlan(date);
    if (plan.taskIds.isEmpty) return 0;
    final tasks = todos.where(
      (task) =>
          plan.taskIds.contains(task.id) &&
          !task.isArchived &&
          task.status != TodoStatus.cancelled,
    );
    final total = tasks.length;
    if (total == 0) return 0;
    return tasks.where((task) => task.status == TodoStatus.completed).length /
        total;
  }

  ProductivityMetrics metrics(Iterable<Todo> todos, {DateTime? date}) {
    final tasks = todos.toList();
    final today = _dateOnly(date ?? _clock());
    final startOfWeek = DateTime(
      today.year,
      today.month,
      today.day - today.weekday + DateTime.monday,
    );
    final startOfMonth = DateTime(today.year, today.month);
    final completed = tasks.where(
      (task) => task.status == TodoStatus.completed,
    );
    final completedAt = <Todo, DateTime>{
      for (final task in completed)
        if (task.actualCompletedAt != null)
          task: _dateOnly(task.actualCompletedAt!),
    };
    final daily = completedAt.values.where((value) => value == today).length;
    final weekly = completedAt.values
        .where(
          (value) =>
              !value.isBefore(startOfWeek) &&
              value.isBefore(
                DateTime(
                  startOfWeek.year,
                  startOfWeek.month,
                  startOfWeek.day + 7,
                ),
              ),
        )
        .length;
    final monthly = completedAt.values
        .where(
          (value) =>
              !value.isBefore(startOfMonth) &&
              value.isBefore(DateTime(today.year, today.month + 1)),
        )
        .length;
    final completedIds = completed.map((task) => task.id).toSet();
    final times = _taskDurations.entries
        .where((entry) => completedIds.contains(entry.key))
        .map((entry) => entry.value)
        .toList();
    final totalTracked = times.fold<Duration>(
      Duration.zero,
      (total, duration) => total + duration,
    );
    final dayStreak = _streak(
      today,
      (day) => completedAt.values.any((value) => value == day),
    );
    final goalStreak = _streak(
      today,
      (day) =>
          completedAt.values.where((value) => value == day).length >=
          dailyGoal(day),
      requiresPositiveGoal: true,
    );
    return ProductivityMetrics(
      dailyCompletedTasks: daily,
      weeklyCompletedTasks: weekly,
      monthlyCompletedTasks: monthly,
      focusSessionsCompleted: _focusSessions.length,
      totalFocusTime: totalFocusTime,
      averageTaskCompletionTime: times.isEmpty
          ? Duration.zero
          : Duration(microseconds: totalTracked.inMicroseconds ~/ times.length),
      productiveDayStreak: dayStreak,
      dailyGoalStreak: goalStreak,
      weeklyGoalAchieved: _weeklyTaskGoal > 0 && weekly >= _weeklyTaskGoal,
    );
  }

  int _streak(
    DateTime today,
    bool Function(DateTime day) achieved, {
    bool requiresPositiveGoal = false,
  }) {
    var current = today;
    if (requiresPositiveGoal && dailyGoal(current) == 0) {
      current = _previousDay(current);
    }
    if (!achieved(current)) current = _previousDay(current);
    var streak = 0;
    while (achieved(current)) {
      if (requiresPositiveGoal && dailyGoal(current) == 0) break;
      streak++;
      current = _previousDay(current);
    }
    return streak;
  }

  DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  DateTime _previousDay(DateTime value) =>
      DateTime(value.year, value.month, value.day - 1);

  String _dateKey(DateTime value) =>
      '${value.year}-${value.month}-${value.day}';

  void _ensureNotRunning() {
    if (focusState == ProductivityTimerState.running) {
      throw StateError('Pause or reset the running focus timer first.');
    }
  }

  void _ensureTicker() {
    if (!_tickerEnabled || _ticker != null) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => refresh());
  }

  void _stopTickerIfIdle() {
    if (focusState == ProductivityTimerState.running ||
        taskTimerState == ProductivityTimerState.running) {
      return;
    }
    _ticker?.cancel();
    _ticker = null;
  }

  void dispose() {
    _ticker?.cancel();
    _ticker = null;
    onChanged = null;
  }
}
