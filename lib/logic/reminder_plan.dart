import '../models/dose_record.dart';
import '../models/medicine.dart';
import '../models/reminder_time.dart';
import '../utils/date_utils.dart';
import 'reminder_text.dart';
import 'schedule_rules.dart';

/// One notification to hand to the Android alarm system.
class PlannedReminder {
  const PlannedReminder({
    required this.medicineId,
    required this.time,
    required this.fireAt,
    required this.repeatsDaily,
    required this.title,
    required this.body,
  });

  final int medicineId;
  final ReminderTime time;

  /// Local wall-clock time of the first (or only) firing.
  final DateTime fireAt;

  /// If true, Android repeats it every day at the same local time.
  final bool repeatsDaily;
  final String title;
  final String body;

  @override
  String toString() =>
      'PlannedReminder(med=$medicineId, $fireAt, daily=$repeatsDaily)';
}

/// When a medicine ends within this many days, individual one-off reminders
/// are scheduled for each remaining day (so reminders stop exactly on the end
/// date even if the app is never opened). Otherwise a daily repeating reminder
/// is used, which keeps working indefinitely without opening the app.
const oneShotHorizonDays = 14;

/// Android allows a limited number of pending alarms per app (Samsung: 500).
const maxPlannedReminders = 400;

/// Builds the complete set of reminders that should be pending right now.
///
/// Strategy (per medicine and reminder time):
///  * Today: a one-off reminder if the time is still ahead and the dose has
///    not been marked as taken already (so an early "taken" press silences
///    today's reminder and does not prompt a second dose).
///  * From tomorrow (or the start date): a daily repeating reminder, or
///    one-off reminders per day if the end date is near.
///
/// The caller cancels all previous reminders and schedules exactly this list,
/// which guarantees there are never duplicates.
List<PlannedReminder> buildReminderPlan({
  required List<Medicine> medicines,
  required DateTime now,
  Set<String> takenSlotsToday = const {},
  int limit = maxPlannedReminders,
}) {
  final today = dateOnly(now);
  final tomorrow = addDays(today, 1);
  final plan = <PlannedReminder>[];

  for (final m in medicines) {
    if (m.id == null || m.isDeleted || !m.isActive) continue;
    final end = m.endDate == null ? null : dateOnly(m.endDate!);
    if (end != null && end.isBefore(today)) continue;

    final title = reminderTitle(m.name);
    final body = reminderBody(
      medicineName: m.name,
      dosage: m.dosage,
      foodInstructions: m.foodInstructions,
    );

    PlannedReminder make(ReminderTime t, DateTime day, bool daily) =>
        PlannedReminder(
          medicineId: m.id!,
          time: t,
          fireAt: t.onDate(day),
          repeatsDaily: daily,
          title: title,
          body: body,
        );

    for (final t in m.reminderTimes) {
      // Today.
      final todaySlot = DoseRecord.slotKeyFor(m.id!, t);
      if (isDoseApplicable(m, today, t) &&
          t.onDate(today).isAfter(now) &&
          !takenSlotsToday.contains(todaySlot)) {
        plan.add(make(t, today, false));
      }

      // Tomorrow onwards.
      final start = dateOnly(m.startDate);
      final first = start.isAfter(tomorrow) ? start : tomorrow;
      if (end != null && end.isBefore(first)) continue;

      if (end != null && daysBetween(first, end) < oneShotHorizonDays) {
        for (var d = first; !d.isAfter(end); d = addDays(d, 1)) {
          plan.add(make(t, d, false));
        }
      } else {
        plan.add(make(t, first, true));
      }
    }
  }

  plan.sort((a, b) => a.fireAt.compareTo(b.fireAt));
  return plan.length > limit ? plan.sublist(0, limit) : plan;
}
