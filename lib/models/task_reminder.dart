enum ReminderKind { atScheduledTime, beforeDue, customInterval }

enum ReminderAnchor { scheduledStart, dueDate }

class TaskReminder {
  TaskReminder({
    required this.id,
    required this.kind,
    required this.anchor,
    this.offset = Duration.zero,
    this.isEnabled = true,
  }) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'Reminder ID cannot be empty.');
    }
    if (offset.isNegative) {
      throw ArgumentError.value(
        offset,
        'offset',
        'Reminder interval cannot be negative.',
      );
    }
    if (kind == ReminderKind.atScheduledTime && offset != Duration.zero) {
      throw ArgumentError('A scheduled-time reminder cannot have an offset.');
    }
    if (kind != ReminderKind.atScheduledTime && offset == Duration.zero) {
      throw ArgumentError('Select a positive reminder interval.');
    }
    if (kind == ReminderKind.beforeDue && anchor != ReminderAnchor.dueDate) {
      throw ArgumentError('A before-due reminder must use the due date.');
    }
  }

  final String id;
  final ReminderKind kind;
  final ReminderAnchor anchor;
  final Duration offset;
  final bool isEnabled;

  TaskReminder copyWith({
    ReminderKind? kind,
    ReminderAnchor? anchor,
    Duration? offset,
    bool? isEnabled,
  }) {
    return TaskReminder(
      id: id,
      kind: kind ?? this.kind,
      anchor: anchor ?? this.anchor,
      offset: offset ?? this.offset,
      isEnabled: isEnabled ?? this.isEnabled,
    );
  }
}
