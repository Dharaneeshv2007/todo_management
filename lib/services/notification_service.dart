abstract interface class NotificationService {
  Future<void> scheduleReminder({
    required String notificationId,
    required DateTime fireAt,
    required String title,
    required String body,
  });

  Future<void> cancelReminder(String notificationId);
}

class UnconfiguredNotificationService implements NotificationService {
  const UnconfiguredNotificationService();

  @override
  Future<void> scheduleReminder({
    required String notificationId,
    required DateTime fireAt,
    required String title,
    required String body,
  }) {
    throw UnsupportedError(
      'Notifications are not configured. Add a platform notification '
      'plugin and request platform permissions before scheduling.',
    );
  }

  @override
  Future<void> cancelReminder(String notificationId) {
    throw UnsupportedError(
      'Notifications are not configured. No platform notifications exist.',
    );
  }
}
