import 'package:flutter_test/flutter_test.dart';
import 'package:todo_mvp/controllers/todo_controller.dart';
import 'package:todo_mvp/models/recurrence_rule.dart';
import 'package:todo_mvp/models/task_reminder.dart';
import 'package:todo_mvp/models/todo.dart';
import 'package:todo_mvp/models/todo_category.dart';
import 'package:todo_mvp/models/todo_input.dart';
import 'package:todo_mvp/models/todo_priority.dart';
import 'package:todo_mvp/models/todo_status.dart';
import 'package:todo_mvp/repositories/in_memory_todo_repository.dart';
import 'package:todo_mvp/services/calendar_schedule_service.dart';
import 'package:todo_mvp/services/notification_service.dart';
import 'package:todo_mvp/services/reminder_schedule_service.dart';
import 'package:todo_mvp/services/schedule_validation.dart';
import 'package:todo_mvp/services/scheduling_service.dart';

Todo _task({
  String id = 'task',
  DateTime? startDate,
  DateTime? dueDate,
  Duration? startTime,
  Duration? dueTime,
  bool allDay = false,
  TodoStatus status = TodoStatus.notStarted,
  List<TaskReminder> reminders = const [],
}) {
  return Todo(
    id: id,
    title: id,
    description: '',
    status: status,
    priority: TodoPriority.medium,
    category: TodoCategory.general,
    startDate: startDate,
    dueDate: dueDate,
    startTime: startTime,
    dueTime: dueTime,
    isAllDay: allDay,
    reminders: reminders,
  );
}

void main() {
  group('SchedulingService recurrence', () {
    const service = SchedulingService();

    test('generates daily, weekday, weekly and selected weekday dates', () {
      final friday = DateTime(2026, 12, 18);
      expect(
        service.nextOccurrence(
          friday,
          RecurrenceRule(frequency: RecurrenceFrequency.daily),
        ),
        DateTime(2026, 12, 19),
      );
      expect(
        service.nextOccurrence(
          friday,
          RecurrenceRule(frequency: RecurrenceFrequency.weekdays),
        ),
        DateTime(2026, 12, 21),
      );
      expect(
        service.nextOccurrence(
          friday,
          RecurrenceRule(frequency: RecurrenceFrequency.weekly),
        ),
        DateTime(2026, 12, 25),
      );
      expect(
        service.nextOccurrence(
          friday,
          RecurrenceRule(
            frequency: RecurrenceFrequency.selectedWeekdays,
            weekdays: [DateTime.monday, DateTime.wednesday],
          ),
        ),
        DateTime(2026, 12, 21),
      );
    });

    test(
      'completing a recurring task creates each next occurrence once',
      () async {
        final controller = TodoController(
          repository: InMemoryTodoRepository(),
          clock: () => DateTime(2026, 1, 31, 12),
        );
        await controller.load();
        final original = await controller.addTodo(
          TodoInput(
            title: 'Monthly task',
            description: '',
            startDate: DateTime(2026, 1, 31),
            dueDate: DateTime(2026, 1, 31),
            startTime: const Duration(hours: 9),
            dueTime: const Duration(hours: 10),
            recurrenceRule: RecurrenceRule(
              frequency: RecurrenceFrequency.monthly,
              repetitionCount: 2,
            ),
          ),
        );

        await controller.setCompleted(original.id, true);
        final firstNext = controller.todos.last;
        expect(controller.todos, hasLength(2));
        expect(
          controller.todos.first.actualCompletedAt,
          DateTime(2026, 1, 31, 12),
        );
        expect(firstNext.startDate, DateTime(2026, 2, 28));
        expect(firstNext.dueDate, DateTime(2026, 2, 28));
        expect(firstNext.dueTime, const Duration(hours: 10));
        expect(firstNext.status, TodoStatus.notStarted);

        await controller.setCompleted(original.id, false);
        await controller.setCompleted(original.id, true);
        expect(controller.todos, hasLength(2));

        await controller.setCompleted(firstNext.id, true);
        final secondNext = controller.todos.last;
        expect(controller.todos, hasLength(3));
        expect(secondNext.startDate, DateTime(2026, 3, 31));
        await controller.setCompleted(secondNext.id, true);
        expect(controller.todos, hasLength(3));
        controller.dispose();
      },
    );

    test(
      'creating a completed recurring task groups its next occurrence with undo',
      () async {
        final now = DateTime(2026, 1, 31, 12);
        final controller = TodoController(
          repository: InMemoryTodoRepository(),
          clock: () => now,
        );
        await controller.load();
        final completed = await controller.addTodo(
          TodoInput(
            title: 'Completed recurring task',
            description: '',
            status: TodoStatus.completed,
            dueDate: DateTime(2026, 1, 31),
            recurrenceRule: RecurrenceRule(
              frequency: RecurrenceFrequency.monthly,
              repetitionCount: 1,
            ),
          ),
        );

        expect(completed.actualCompletedAt, now);
        expect(controller.todos, hasLength(2));
        expect(controller.todos.last.dueDate, DateTime(2026, 2, 28));
        await controller.undo();
        expect(controller.todos, isEmpty);
        await controller.redo();
        expect(controller.todos, hasLength(2));
        controller.dispose();
      },
    );

    test('clamps short months without losing the original monthly anchor', () {
      final rule = RecurrenceRule(
        frequency: RecurrenceFrequency.monthly,
        anchorMonth: 1,
        anchorDay: 31,
      );
      expect(
        service.nextOccurrence(DateTime(2026, 1, 31), rule),
        DateTime(2026, 2, 28),
      );
      expect(
        service.nextOccurrence(DateTime(2026, 2, 28), rule),
        DateTime(2026, 3, 31),
      );
    });

    test('handles yearly leap dates, custom intervals and recurrence ends', () {
      final yearly = RecurrenceRule(
        frequency: RecurrenceFrequency.yearly,
        anchorMonth: 2,
        anchorDay: 29,
      );
      expect(
        service.nextOccurrence(DateTime(2024, 2, 29), yearly),
        DateTime(2025, 2, 28),
      );
      expect(
        service.nextOccurrence(DateTime(2027, 2, 28), yearly),
        DateTime(2028, 2, 29),
      );
      expect(
        service.nextOccurrence(
          DateTime(2026, 1, 5),
          RecurrenceRule(
            frequency: RecurrenceFrequency.custom,
            interval: 2,
            intervalUnit: RecurrenceIntervalUnit.weeks,
          ),
        ),
        DateTime(2026, 1, 19),
      );
      expect(
        service.nextOccurrence(
          DateTime(2026, 1, 5),
          RecurrenceRule(
            frequency: RecurrenceFrequency.daily,
            endDate: DateTime(2026, 1, 5),
          ),
        ),
        isNull,
      );
      expect(
        service.canGenerateOccurrence(
          rule: RecurrenceRule(
            frequency: RecurrenceFrequency.daily,
            repetitionCount: 1,
          ),
          nextOccurrenceIndex: 1,
        ),
        isTrue,
      );
      expect(
        service.canGenerateOccurrence(
          rule: RecurrenceRule(
            frequency: RecurrenceFrequency.daily,
            repetitionCount: 1,
          ),
          nextOccurrenceIndex: 2,
        ),
        isFalse,
      );
    });

    test('uses calendar arithmetic across UTC dates', () {
      final next = service.nextOccurrence(
        DateTime.utc(2026, 3, 7, 9),
        RecurrenceRule(frequency: RecurrenceFrequency.daily),
      );
      expect(next, DateTime.utc(2026, 3, 8));
      expect(next!.isUtc, isTrue);
    });
  });

  group('ReminderScheduleService', () {
    const service = ReminderScheduleService();

    test(
      'calculates multiple enabled reminder instants and skips disabled',
      () {
        final task = _task(
          startDate: DateTime(2026, 12, 20),
          startTime: const Duration(hours: 9),
          dueDate: DateTime(2026, 12, 20),
          dueTime: const Duration(hours: 17),
          reminders: [
            TaskReminder(
              id: 'start',
              kind: ReminderKind.atScheduledTime,
              anchor: ReminderAnchor.scheduledStart,
            ),
            TaskReminder(
              id: 'before-due',
              kind: ReminderKind.beforeDue,
              anchor: ReminderAnchor.dueDate,
              offset: const Duration(minutes: 30),
            ),
            TaskReminder(
              id: 'custom',
              kind: ReminderKind.customInterval,
              anchor: ReminderAnchor.scheduledStart,
              offset: const Duration(hours: 2),
            ),
            TaskReminder(
              id: 'disabled',
              kind: ReminderKind.beforeDue,
              anchor: ReminderAnchor.dueDate,
              offset: const Duration(days: 1),
              isEnabled: false,
            ),
          ],
        );
        final scheduled = service.calculateForTask(task);

        expect(scheduled, hasLength(3));
        expect(
          scheduled.map((reminder) => reminder.fireAt),
          containsAll([
            DateTime(2026, 12, 20, 9),
            DateTime(2026, 12, 20, 16, 30),
            DateTime(2026, 12, 20, 7),
          ]),
        );
        expect(
          scheduled.map((reminder) => reminder.notificationId).toSet(),
          hasLength(3),
        );
      },
    );

    test('all-day due reminders target the end of the local due date', () {
      final task = _task(
        dueDate: DateTime(2026, 12, 20),
        allDay: true,
        reminders: [
          TaskReminder(
            id: 'eve',
            kind: ReminderKind.beforeDue,
            anchor: ReminderAnchor.dueDate,
            offset: const Duration(hours: 1),
          ),
        ],
      );

      expect(
        service.calculateForTask(task).single.fireAt,
        DateTime(2026, 12, 20, 22, 59, 59, 999),
      );
    });

    test(
      'notification abstraction reports that platform delivery is absent',
      () {
        const notifications = UnconfiguredNotificationService();
        expect(
          () => notifications.scheduleReminder(
            notificationId: 'n1',
            fireAt: DateTime(2026),
            title: 'Reminder',
            body: 'Task',
          ),
          throwsUnsupportedError,
        );
      },
    );
  });

  group('Schedule validation and overdue detection', () {
    test(
      'rejects invalid date order, due time order and all-day clock times',
      () {
        void validate({
          DateTime? startDate,
          DateTime? dueDate,
          Duration? startTime,
          Duration? dueTime,
          bool allDay = false,
        }) {
          ScheduleValidation.validate(
            startDate: startDate,
            dueDate: dueDate,
            startTime: startTime,
            dueTime: dueTime,
            endTime: null,
            estimatedDuration: null,
            isAllDay: allDay,
          );
        }

        expect(
          () => validate(
            startDate: DateTime(2026, 12, 21),
            dueDate: DateTime(2026, 12, 20),
          ),
          throwsArgumentError,
        );
        expect(
          () => validate(
            startDate: DateTime(2026, 12, 20),
            dueDate: DateTime(2026, 12, 20),
            startTime: const Duration(hours: 12),
            dueTime: const Duration(hours: 11),
          ),
          throwsArgumentError,
        );
        expect(
          () => validate(
            dueDate: DateTime(2026, 12, 20),
            dueTime: const Duration(hours: 9),
            allDay: true,
          ),
          throwsArgumentError,
        );
      },
    );

    test('detects date-only and timed overdue tasks consistently', () {
      const service = SchedulingService();
      final now = DateTime(2026, 12, 20, 12);
      expect(
        service.isOverdue(_task(dueDate: DateTime(2026, 12, 19)), now),
        isTrue,
      );
      expect(
        service.isOverdue(_task(dueDate: DateTime(2026, 12, 20)), now),
        isFalse,
      );
      expect(
        service.isOverdue(
          _task(
            dueDate: DateTime(2026, 12, 20),
            dueTime: const Duration(hours: 11),
          ),
          now,
        ),
        isTrue,
      );
      expect(
        service.isOverdue(
          _task(
            dueDate: DateTime(2026, 12, 20),
            dueTime: const Duration(hours: 13),
          ),
          now,
        ),
        isFalse,
      );
      expect(
        service.isOverdue(
          _task(dueDate: DateTime(2026, 12, 19), status: TodoStatus.completed),
          now,
        ),
        isFalse,
      );
    });
  });

  test('calendar service returns day, week, month and upcoming views', () {
    const service = CalendarScheduleService();
    final today = DateTime(2026, 12, 16, 12);
    final tasks = [
      _task(id: 'today', startDate: DateTime(2026, 12, 16)),
      _task(id: 'tomorrow', dueDate: DateTime(2026, 12, 17)),
      _task(id: 'next-month', dueDate: DateTime(2027, 1, 2)),
    ];

    expect(service.forDay(tasks, today).map((task) => task.id), ['today']);
    expect(service.forWeek(tasks, today).map((task) => task.id), [
      'today',
      'tomorrow',
    ]);
    expect(service.forMonth(tasks, today).map((task) => task.id), [
      'today',
      'tomorrow',
    ]);
    expect(
      service
          .upcomingDeadlines(tasks, now: today, days: 30)
          .map((task) => task.id),
      ['tomorrow', 'next-month'],
    );
  });

  test('archived and inactive tasks do not expose live schedules', () async {
    final today = DateTime(2026, 12, 16, 12);
    final controller = TodoController(
      repository: InMemoryTodoRepository(),
      clock: () => today,
    );
    await controller.load();
    final active = await controller.addTodo(
      TodoInput(
        title: 'Active schedule',
        description: '',
        dueDate: DateTime(2026, 12, 16),
        reminders: [
          TaskReminder(
            id: 'active-reminder',
            kind: ReminderKind.beforeDue,
            anchor: ReminderAnchor.dueDate,
            offset: const Duration(minutes: 15),
          ),
        ],
      ),
    );
    final archived = await controller.addTodo(
      TodoInput(
        title: 'Archived schedule',
        description: '',
        dueDate: DateTime(2026, 12, 16),
        reminders: [
          TaskReminder(
            id: 'archived-reminder',
            kind: ReminderKind.beforeDue,
            anchor: ReminderAnchor.dueDate,
            offset: const Duration(minutes: 15),
          ),
        ],
      ),
    );
    final completed = await controller.addTodo(
      TodoInput(
        title: 'Completed schedule',
        description: '',
        dueDate: DateTime(2026, 12, 16),
        reminders: [
          TaskReminder(
            id: 'completed-reminder',
            kind: ReminderKind.beforeDue,
            anchor: ReminderAnchor.dueDate,
            offset: const Duration(minutes: 15),
          ),
        ],
      ),
    );
    await controller.setArchived(archived.id, true);
    await controller.setCompleted(completed.id, true);

    expect(
      controller.tasksScheduledToday.map((task) => task.id),
      containsAll([active.id, completed.id]),
    );
    expect(controller.tasksScheduledToday, hasLength(2));
    expect(controller.upcomingDeadlines.map((task) => task.id), [active.id]);
    expect(controller.scheduledReminders.map((item) => item.taskId), [
      active.id,
    ]);
    controller.dispose();
  });
}
