import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/productivity_analytics.dart';
import '../models/todo_priority.dart';

class ProductivityDashboard extends StatelessWidget {
  const ProductivityDashboard({
    super.key,
    required this.analytics,
    required this.selectedPreset,
    required this.onPresetSelected,
    required this.onChooseCustomRange,
  });

  final ProductivityAnalytics analytics;
  final ProductivityRangePreset selectedPreset;
  final ValueChanged<ProductivityRangePreset> onPresetSelected;
  final VoidCallback onChooseCustomRange;

  @override
  Widget build(BuildContext context) {
    final stats = analytics.stats;
    final colors = Theme.of(context).colorScheme;
    final priorities = [
      for (final priority in TodoPriority.values)
        ProductivityChartPoint(
          label: priority.label,
          value: (analytics.priorityDistribution[priority] ?? 0).toDouble(),
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Productivity dashboard', style: _titleStyle(context)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: ProductivityRangePreset.values.map((preset) {
            return ChoiceChip(
              label: Text(preset.label),
              selected: selectedPreset == preset,
              onSelected: (_) {
                if (preset == ProductivityRangePreset.custom) {
                  onChooseCustomRange();
                } else {
                  onPresetSelected(preset);
                }
              },
            );
          }).toList(),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                selectedPreset == ProductivityRangePreset.custom
                    ? analytics.range.label
                    : '${selectedPreset.label} · ${analytics.range.label}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              Text(
                'Active task counts exclude archived and trashed tasks. '
                'Completion history uses recorded completion dates.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _stat(context, 'Total tasks', stats.totalTasks),
            _stat(context, 'Completed', stats.completedTasks),
            _stat(context, 'Completed today', stats.completedToday),
            _stat(context, 'Completed this week', stats.completedThisWeek),
            _stat(context, 'Completed this month', stats.completedThisMonth),
            _stat(context, 'Pending', stats.pendingTasks),
            _stat(context, 'In progress', stats.inProgressTasks),
            _stat(context, 'Overdue', stats.overdueTasks),
            _stat(context, 'Due today', stats.dueTodayTasks),
            _stat(context, 'Upcoming · 7 days', stats.upcomingTasks),
            _stat(context, 'High priority', stats.highPriorityTasks),
            _stat(context, 'Critical', stats.criticalPriorityTasks),
            _stat(context, 'Archived', stats.archivedTasks),
            _stat(context, 'Unfinished', stats.unfinishedTasks),
            _stat(
              context,
              'Productive streak',
              analytics.productiveDayStreak,
              ' days',
            ),
            _stat(
              context,
              'Completion rate',
              (stats.completionRate * 100).round(),
              '%',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: _comparisonValue(
                    context,
                    'This week',
                    analytics.weekComparison.currentWeek,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _comparisonValue(
                    context,
                    'Previous week',
                    analytics.weekComparison.previousWeek,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Week over week',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      Text(
                        _weekChange(analytics.weekComparison),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        _BarChartCard(
          title: 'Daily task completion · selected range',
          points: analytics.dailyCompletion,
          color: colors.primary,
          emptyMessage: 'No dates in this range.',
        ),
        _BarChartCard(
          title: 'Weekly productivity · this week',
          points: analytics.weeklyCompletion,
          color: colors.tertiary,
        ),
        _BarChartCard(
          title: 'Monthly productivity trend · last 12 months',
          points: analytics.monthlyTrend,
          color: colors.secondary,
        ),
        _ProgressCard(
          title: 'Category progress',
          rows: analytics.categoryProgress,
          emptyMessage: 'No categories to report.',
        ),
        _BarChartCard(
          title: 'Priority distribution · active tasks',
          points: priorities,
          color: colors.error,
        ),
        _ProgressCard(
          title: 'Project progress',
          rows: analytics.projectProgress,
          emptyMessage: 'No projects yet.',
        ),
        _BarChartCard(
          title: 'Focus time · selected range (minutes)',
          points: analytics.focusTimeByDay,
          color: colors.primary,
          valueSuffix: 'm',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Focus and time estimates', style: _titleStyle(context)),
                const SizedBox(height: 8),
                Text(
                  'Focus time in range: ${_duration(analytics.focusTimeInRange)}',
                ),
                Text(
                  'Task time tracked in range: ${_duration(analytics.taskTimeInRange)}',
                ),
                const Divider(),
                Text(
                  'Completed tasks in range: ${analytics.completionsInRange}',
                ),
                Text(
                  'Estimated time: ${_duration(analytics.estimatedTimeForCompletedTasks)}',
                ),
                Text(
                  'Actual tracked time: ${_duration(analytics.actualTimeForCompletedTasks)}',
                ),
                Text(
                  _estimateDifference(analytics),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Most productive weekdays', style: _titleStyle(context)),
                const SizedBox(height: 8),
                if (analytics.mostProductiveWeekdays.isEmpty)
                  const Text('No completion data for this range.')
                else
                  ...analytics.mostProductiveWeekdays
                      .take(3)
                      .map(
                        (point) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Expanded(child: Text(point.label)),
                              Text(point.detail ?? ''),
                            ],
                          ),
                        ),
                      ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  TextStyle? _titleStyle(BuildContext context) =>
      Theme.of(context).textTheme.titleLarge;

  Widget _stat(
    BuildContext context,
    String label,
    num value, [
    String suffix = '',
  ]) => SizedBox(
    width: 145,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(
              '$value$suffix',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ],
        ),
      ),
    ),
  );

  Widget _comparisonValue(BuildContext context, String label, int value) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          Text(
            '$value completed',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      );

  String _weekChange(WeekProductivityComparison comparison) {
    final difference = comparison.difference;
    final direction = difference > 0 ? '+' : '';
    final percentage = comparison.percentChange;
    return '$direction$difference'
        '${percentage == null ? '' : ' ($direction${percentage.toStringAsFixed(0)}%)'}';
  }

  String _estimateDifference(ProductivityAnalytics analytics) {
    final difference =
        analytics.actualTimeForCompletedTasks -
        analytics.estimatedTimeForCompletedTasks;
    if (difference == Duration.zero) return 'Actual time matches estimate.';
    final comparison = difference.isNegative ? 'under' : 'over';
    return 'Actual time is ${_duration(difference.abs())} $comparison estimate.';
  }

  String _duration(Duration value) {
    final hours = value.inHours;
    final minutes = value.inMinutes.remainder(60);
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${value.inMinutes}m';
  }
}

class _BarChartCard extends StatelessWidget {
  const _BarChartCard({
    required this.title,
    required this.points,
    required this.color,
    this.emptyMessage = 'No data yet.',
    this.valueSuffix = '',
  });

  final String title;
  final List<ProductivityChartPoint> points;
  final Color color;
  final String emptyMessage;
  final String valueSuffix;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            if (points.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(child: Text(emptyMessage)),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final chartWidth = math.max(
                    constraints.maxWidth,
                    points.length * 52.0,
                  );
                  final maximum = points.fold<double>(
                    0,
                    (value, point) => math.max(value, point.value),
                  );
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: chartWidth,
                      height: 160,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: points.map((point) {
                          final fraction = maximum == 0
                              ? 0.0
                              : (point.value / maximum).clamp(0.0, 1.0);
                          final barHeight = fraction == 0
                              ? 2.0
                              : 100 * fraction;
                          return SizedBox(
                            width: chartWidth / points.length,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '${point.value.round()}$valueSuffix',
                                  style: Theme.of(context).textTheme.labelSmall,
                                  maxLines: 1,
                                ),
                                const SizedBox(height: 4),
                                SizedBox(
                                  height: 100,
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      width: 22,
                                      height: barHeight,
                                      decoration: BoxDecoration(
                                        color: color,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(4),
                                            ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  point.label,
                                  style: Theme.of(context).textTheme.labelSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.title,
    required this.rows,
    required this.emptyMessage,
  });

  final String title;
  final List<ProductivityProgress> rows;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (rows.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(emptyMessage),
              )
            else
              ...rows.map(
                (row) => Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(row.label)),
                          Text('${row.completed}/${row.total}'),
                          const SizedBox(width: 8),
                          Text('${(row.progress * 100).round()}%'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(value: row.progress),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
