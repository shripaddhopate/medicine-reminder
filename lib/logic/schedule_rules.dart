import '../models/medicine.dart';
import '../models/reminder_time.dart';
import '../utils/date_utils.dart';

/// Doses scheduled up to this long before a medicine was added are still
/// created on the day it was added (so a dose just taken can be recorded).
/// Earlier doses on that day are skipped so a new medicine does not instantly
/// show up as "missed".
const creationGracePeriod = Duration(hours: 1);

/// Whether [m] should be taken on calendar day [date].
bool isMedicineScheduledOn(Medicine m, DateTime date) {
  if (m.isDeleted || !m.isActive) return false;
  final d = dateOnly(date);
  if (d.isBefore(dateOnly(m.startDate))) return false;
  final end = m.endDate;
  if (end != null && d.isAfter(dateOnly(end))) return false;
  return true;
}

/// Whether a dose record should exist for [m] on [date] at [time].
bool isDoseApplicable(Medicine m, DateTime date, ReminderTime time) {
  if (!isMedicineScheduledOn(m, date)) return false;
  final created = m.createdAt;
  final d = dateOnly(date);
  if (d.isBefore(dateOnly(created))) return false;
  if (isSameDay(d, created) &&
      time.onDate(d).isBefore(created.subtract(creationGracePeriod))) {
    return false;
  }
  return true;
}
