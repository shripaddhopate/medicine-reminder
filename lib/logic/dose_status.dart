import '../models/dose_record.dart';
import '../utils/date_utils.dart';

/// How a dose is shown to the user.
enum DoseStatus {
  /// Confirmed by the user. Green.
  taken,

  /// Scheduled later today. Grey.
  upcoming,

  /// Time has come (or passed recently) and it is not marked yet. Orange.
  pending,

  /// Well past its time (or from an earlier day) and not marked. Red.
  missed,
}

class DoseStatusRules {
  /// After this long without confirmation, a pending dose is shown as MISSED.
  /// It still stays on the dashboard and can still be recorded as taken.
  static const missedAfter = Duration(hours: 2);

  /// An upcoming dose can be confirmed this long before its scheduled time
  /// (people often take morning tablets a little early).
  static const earlyConfirmWindow = Duration(minutes: 60);
}

DoseStatus statusOf(DoseRecord dose, DateTime now) {
  if (dose.isTaken) return DoseStatus.taken;
  final scheduled = dose.scheduledAt;
  if (scheduled.isAfter(now)) return DoseStatus.upcoming;
  if (!isSameDay(dose.scheduledDate, now) && dose.scheduledDate.isBefore(dateOnly(now))) {
    return DoseStatus.missed;
  }
  if (now.difference(scheduled) > DoseStatusRules.missedAfter) {
    return DoseStatus.missed;
  }
  return DoseStatus.pending;
}

/// Whether the big "I HAVE TAKEN IT" button is shown for this dose.
/// Only for today's doses that are not yet taken, and not too early.
bool canMarkTaken(DoseRecord dose, DateTime now) {
  if (dose.isTaken) return false;
  if (!isSameDay(dose.scheduledDate, now)) return false;
  final status = statusOf(dose, now);
  if (status == DoseStatus.upcoming) {
    return dose.scheduledAt.difference(now) <= DoseStatusRules.earlyConfirmWindow;
  }
  return true;
}

class DayProgress {
  const DayProgress({
    required this.total,
    required this.taken,
    required this.missed,
  });

  factory DayProgress.of(List<DoseRecord> doses, DateTime now) {
    var taken = 0;
    var missed = 0;
    for (final d in doses) {
      final s = statusOf(d, now);
      if (s == DoseStatus.taken) taken++;
      if (s == DoseStatus.missed) missed++;
    }
    return DayProgress(total: doses.length, taken: taken, missed: missed);
  }

  final int total;
  final int taken;
  final int missed;

  /// Not yet taken (includes upcoming, pending and missed).
  int get remaining => total - taken;

  double get fraction => total == 0 ? 0 : taken / total;
}
