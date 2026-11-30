import '../models/medicine.dart';

/// Anything that can register the reminders for a set of medicines with the
/// operating system. The real implementation is NotificationService; tests
/// use a fake.
abstract class ReminderScheduler {
  /// Replaces ALL previously scheduled medicine reminders with the ones
  /// needed for [medicines] (cancel + reschedule, so never duplicates).
  Future<void> syncReminders({
    required List<Medicine> medicines,
    required Set<String> takenSlotsToday,
    required DateTime now,
  });
}
