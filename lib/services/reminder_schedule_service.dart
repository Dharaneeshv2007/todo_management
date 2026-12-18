import '../models/todo.dart';
import 'scheduling_service.dart';

class ScheduledReminder {
  const ScheduledReminder({
    required this.taskId,
    required this.reminderId,
    required this.fireAt,
  });

  final String taskId;
  final String reminderId;
  final DateTime fireAt;

  String get notificationId => '$taskId:$reminderId';
}

class ReminderScheduleService {
  const ReminderScheduleService({
    this.schedulingService = const SchedulingService(),
  });

  final SchedulingService schedulingService;

  List<ScheduledReminder> calculateForTask(Todo todo) {
    return todo.reminders
        .where((reminder) => reminder.isEnabled)
        .map((reminder) {
          final fireAt = schedulingService.reminderTime(todo, reminder);
          if (fireAt == null) return null;
          return ScheduledReminder(
            taskId: todo.id,
            reminderId: reminder.id,
            fireAt: fireAt,
          );
        })
        .whereType<ScheduledReminder>()
        .toList();
  }

  List<ScheduledReminder> calculate(Iterable<Todo> todos) =>
      todos.expand(calculateForTask).toList()
        ..sort((a, b) => a.fireAt.compareTo(b.fireAt));
}
