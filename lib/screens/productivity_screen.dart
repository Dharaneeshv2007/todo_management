import 'package:flutter/material.dart';

import '../controllers/productivity_controller.dart';
import '../controllers/todo_controller.dart';
import '../models/productivity_models.dart';
import '../models/productivity_analytics.dart';
import '../services/productivity_analytics_service.dart';
import '../widgets/productivity_dashboard.dart';

class ProductivityScreen extends StatefulWidget {
  const ProductivityScreen({
    super.key,
    required this.todoController,
    required this.productivityController,
  });

  final TodoController todoController;
  final ProductivityController productivityController;

  @override
  State<ProductivityScreen> createState() => _ProductivityScreenState();
}

class _ProductivityScreenState extends State<ProductivityScreen> {
  late final TextEditingController _dailyGoalController;
  late final TextEditingController _weeklyGoalController;
  String? _selectedTaskId;
  ProductivityRangePreset _selectedRangePreset =
      ProductivityRangePreset.thisWeek;
  ProductivityDateRange? _customRange;

  ProductivityController get _productivity => widget.productivityController;
  TodoController get _todos => widget.todoController;

  @override
  void initState() {
    super.initState();
    _dailyGoalController = TextEditingController(
      text: '${_productivity.service.dailyGoal()}',
    );
    _weeklyGoalController = TextEditingController(
      text: '${_productivity.service.weeklyGoal}',
    );
    _selectedTaskId = _todos.todos.firstOrNull?.id;
  }

  @override
  void dispose() {
    _productivity.pauseTimers();
    _dailyGoalController.dispose();
    _weeklyGoalController.dispose();
    super.dispose();
  }

  int? _positiveInteger(String value) {
    final parsed = int.tryParse(value);
    return parsed == null || parsed < 0 ? null : parsed;
  }

  void _showValidationMessage() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Enter zero or a positive whole number.')),
    );
  }

  String _duration(Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes.remainder(60);
    final seconds = value.inSeconds.remainder(60);
    return hours > 0
        ? '${hours}h ${minutes}m'
        : minutes > 0
        ? '${minutes}m ${seconds}s'
        : '${seconds}s';
  }

  Future<void> _startCustomFocus() async {
    final durationController = TextEditingController(text: '25');
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Custom focus duration'),
        content: TextField(
          controller: durationController,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Minutes'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, durationController.text.trim()),
            child: const Text('Start'),
          ),
        ],
      ),
    );
    durationController.dispose();
    if (value == null) return;
    final minutes = int.tryParse(value);
    if (minutes == null || minutes < 1) {
      _showValidationMessage();
      return;
    }
    _productivity.service.startFocus(
      taskId: _selectedTaskId,
      duration: Duration(minutes: minutes),
    );
  }

  void _saveDailyGoal(String value) {
    final goal = _positiveInteger(value);
    if (goal == null) {
      _showValidationMessage();
      return;
    }
    _productivity.service.setDailyPlanGoal(goal);
  }

  void _saveWeeklyGoal(String value) {
    final goal = _positiveInteger(value);
    if (goal == null) {
      _showValidationMessage();
      return;
    }
    _productivity.service.setWeeklyGoal(goal);
  }

  Future<void> _chooseCustomRange() async {
    final now = DateTime.now();
    final initialRange =
        _customRange ??
        ProductivityDateRange.forPreset(ProductivityRangePreset.thisWeek, now);
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: DateTimeRange(
        start: initialRange.start,
        end: initialRange.end,
      ),
      helpText: 'Select analytics date range',
    );
    if (selected == null || !mounted) return;
    setState(() {
      _selectedRangePreset = ProductivityRangePreset.custom;
      _customRange = ProductivityDateRange(
        start: selected.start,
        end: selected.end,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_productivity, _todos]),
      builder: (context, _) {
        final service = _productivity.service;
        final allTasks = _todos.todos;
        final tasks = allTasks.where((task) => !task.isArchived).toList();
        final plan = service.dailyPlan();
        final metrics = service.metrics(allTasks);
        final now = DateTime.now();
        final range = _selectedRangePreset == ProductivityRangePreset.custom
            ? _customRange ??
                  ProductivityDateRange.forPreset(
                    ProductivityRangePreset.custom,
                    now,
                  )
            : ProductivityDateRange.forPreset(_selectedRangePreset, now);
        final analytics = const ProductivityAnalyticsService().analyze(
          todos: allTasks,
          trashedTodos: _todos.deletedTodos,
          projects: _todos.projects,
          categories: _todos.categories,
          focusSessions: service.focusSessions,
          taskTimeRecords: service.taskTimeRecords,
          range: range,
          now: now,
        );
        final selectedTask = tasks
            .where((task) => task.id == _selectedTaskId)
            .firstOrNull;
        final estimateDifference = selectedTask == null
            ? null
            : service.compareEstimateWithActual(selectedTask);

        return Scaffold(
          appBar: AppBar(title: const Text('Productivity & Focus')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ProductivityDashboard(
                analytics: analytics,
                selectedPreset: _selectedRangePreset,
                onPresetSelected: (preset) => setState(() {
                  _selectedRangePreset = preset;
                }),
                onChooseCustomRange: _chooseCustomRange,
              ),
              _sectionTitle(context, 'Pomodoro focus'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(switch (service.focusPhase) {
                        FocusPhase.focus => 'Focus',
                        FocusPhase.shortBreak => 'Short break',
                        FocusPhase.longBreak => 'Long break',
                        FocusPhase.breakPostponement => 'Break postponed',
                      }, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text(
                        _duration(service.focusRemaining),
                        style: Theme.of(context).textTheme.displayMedium,
                      ),
                      if (tasks.isNotEmpty)
                        DropdownButtonFormField<String?>(
                          initialValue:
                              tasks.any((task) => task.id == _selectedTaskId)
                              ? _selectedTaskId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Associate focus with task',
                          ),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('No task'),
                            ),
                            ...tasks.map(
                              (task) => DropdownMenuItem<String?>(
                                value: task.id,
                                child: Text(task.title),
                              ),
                            ),
                          ],
                          onChanged: (value) =>
                              setState(() => _selectedTaskId = value),
                        ),
                      const SizedBox(height: 8),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        children: [
                          if (service.focusState ==
                              ProductivityTimerState.running)
                            OutlinedButton.icon(
                              onPressed: service.pauseFocus,
                              icon: const Icon(Icons.pause),
                              label: const Text('Pause'),
                            )
                          else if (service.focusState ==
                              ProductivityTimerState.paused)
                            FilledButton.icon(
                              onPressed: service.resumeFocus,
                              icon: const Icon(Icons.play_arrow),
                              label: const Text('Resume'),
                            )
                          else if (service.focusState !=
                              ProductivityTimerState.completed)
                            FilledButton.icon(
                              onPressed: () =>
                                  service.startFocus(taskId: _selectedTaskId),
                              icon: const Icon(Icons.play_arrow),
                              label: const Text('Start 25 min'),
                            ),
                          if (service.focusState !=
                                  ProductivityTimerState.running &&
                              service.focusState !=
                                  ProductivityTimerState.paused)
                            OutlinedButton(
                              onPressed: _startCustomFocus,
                              child: const Text('Custom focus'),
                            ),
                          if (service.focusState != ProductivityTimerState.idle)
                            TextButton(
                              onPressed: service.resetFocus,
                              child: const Text('Reset'),
                            ),
                        ],
                      ),
                      if (service.breakSuggested) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Focus complete. Suggested break: '
                          '${service.suggestedBreakDuration.inMinutes} minutes.',
                        ),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: () => service.startBreak(
                                long:
                                    service.suggestedBreakDuration ==
                                    service.longBreakDuration,
                              ),
                              child: const Text('Start suggested break'),
                            ),
                            TextButton(
                              onPressed: service.skipBreak,
                              child: const Text('Skip'),
                            ),
                            TextButton(
                              onPressed: service.postponeBreak,
                              child: const Text('Postpone 5 min'),
                            ),
                          ],
                        ),
                      ],
                      Text(
                        'Completed focus sessions: '
                        '${service.completedFocusSessionCount}',
                      ),
                    ],
                  ),
                ),
              ),
              _sectionTitle(context, 'Task time tracking'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DropdownButtonFormField<String?>(
                        initialValue:
                            tasks.any((task) => task.id == _selectedTaskId)
                            ? _selectedTaskId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Task to track',
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Choose a task'),
                          ),
                          ...tasks.map(
                            (task) => DropdownMenuItem<String?>(
                              value: task.id,
                              child: Text(task.title),
                            ),
                          ),
                        ],
                        onChanged:
                            service.taskTimerState ==
                                ProductivityTimerState.running
                            ? null
                            : (value) =>
                                  setState(() => _selectedTaskId = value),
                      ),
                      const SizedBox(height: 8),
                      Text('Tracked: ${_duration(service.taskTimerElapsed)}'),
                      Wrap(
                        spacing: 8,
                        children: [
                          if (service.taskTimerState ==
                                  ProductivityTimerState.idle &&
                              _selectedTaskId != null)
                            FilledButton(
                              onPressed: () =>
                                  service.startTaskTimer(_selectedTaskId!),
                              child: const Text('Start timer'),
                            ),
                          if (service.taskTimerState ==
                              ProductivityTimerState.running)
                            OutlinedButton(
                              onPressed: service.pauseTaskTimer,
                              child: const Text('Pause timer'),
                            ),
                          if (service.taskTimerState ==
                              ProductivityTimerState.paused)
                            FilledButton(
                              onPressed: service.resumeTaskTimer,
                              child: const Text('Resume timer'),
                            ),
                          if (service.taskTimerState !=
                              ProductivityTimerState.idle)
                            TextButton(
                              onPressed: service.stopTaskTimer,
                              child: const Text('Stop & save'),
                            ),
                        ],
                      ),
                      if (estimateDifference != null)
                        Text(
                          estimateDifference.isNegative
                              ? 'Tracked ${_duration(estimateDifference.abs())} '
                                    'under estimate'
                              : 'Tracked ${_duration(estimateDifference)} '
                                    'over estimate',
                        ),
                    ],
                  ),
                ),
              ),
              _sectionTitle(context, 'Daily plan & goals'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _dailyGoalController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Daily task target',
                              ),
                              onSubmitted: _saveDailyGoal,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: _weeklyGoalController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Weekly task target',
                              ),
                              onSubmitted: _saveWeeklyGoal,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Save goals',
                            onPressed: () {
                              _saveDailyGoal(_dailyGoalController.text);
                              _saveWeeklyGoal(_weeklyGoalController.text);
                            },
                            icon: const Icon(Icons.check),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Daily plan completion: '
                        '${(service.dailyPlanCompletion(tasks) * 100).round()}%',
                      ),
                      LinearProgressIndicator(
                        value: service.dailyPlanCompletion(tasks),
                      ),
                      const SizedBox(height: 8),
                      ...tasks.map(
                        (task) => CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(task.title),
                          value: plan.taskIds.contains(task.id),
                          onChanged: (selected) => service.setDailyPlanTask(
                            task.id,
                            selected ?? false,
                          ),
                        ),
                      ),
                      Text(
                        'Unfinished planned tasks '
                        '(${service.unfinishedPlannedTasks(tasks).length})',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      ...service
                          .unfinishedPlannedTasks(tasks)
                          .map((task) => Text('• ${task.title}')),
                      if (plan.dailyGoal > 0)
                        Text(
                          'Daily goal progress: '
                          '${metrics.dailyCompletedTasks}/${plan.dailyGoal}',
                        ),
                    ],
                  ),
                ),
              ),
              _sectionTitle(context, 'Productivity overview'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _metric('Completed today', '${metrics.dailyCompletedTasks}'),
                  _metric('This week', '${metrics.weeklyCompletedTasks}'),
                  _metric('This month', '${metrics.monthlyCompletedTasks}'),
                  _metric(
                    'Focus sessions',
                    '${metrics.focusSessionsCompleted}',
                  ),
                  _metric('Focus time', _duration(metrics.totalFocusTime)),
                  _metric(
                    'Avg. task time',
                    _duration(metrics.averageTaskCompletionTime),
                  ),
                  _metric(
                    'Productive streak',
                    '${metrics.productiveDayStreak} d',
                  ),
                  _metric('Goal streak', '${metrics.dailyGoalStreak} d'),
                  _metric(
                    'Weekly goal',
                    metrics.weeklyGoalAchieved ? 'Achieved' : 'In progress',
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _sectionTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(title, style: Theme.of(context).textTheme.titleLarge),
  );

  Widget _metric(String label, String value) => SizedBox(
    width: 155,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.titleMedium),
          ],
        ),
      ),
    ),
  );
}
