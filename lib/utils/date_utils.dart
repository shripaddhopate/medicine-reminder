import '../models/reminder_time.dart';

/// Date helpers. All dates are local calendar dates.
/// Day arithmetic uses the DateTime(y, m, d + n) constructor instead of adding
/// a Duration, so that daylight-saving transitions never shift the date.

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime addDays(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Number of calendar days from [from] to [to] (can be negative).
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// Storage format `yyyy-MM-dd`. Sorts correctly as text.
String toDateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseDateKey(String key) {
  final p = key.split('-');
  if (p.length != 3) throw FormatException('Invalid date "$key"');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

const _weekdays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July',
  'August', 'September', 'October', 'November', 'December'
];

/// e.g. "9:05 AM"
String formatHourMinute(int hour, int minute) {
  final period = hour < 12 ? 'AM' : 'PM';
  var h = hour % 12;
  if (h == 0) h = 12;
  return '$h:${minute.toString().padLeft(2, '0')} $period';
}

String formatReminderTime(ReminderTime t) => formatHourMinute(t.hour, t.minute);

String formatClock(DateTime d) => formatHourMinute(d.hour, d.minute);

/// e.g. "Friday, 27 November"
String formatLongDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

/// e.g. "27 Nov 2026"
String formatShortDate(DateTime d) =>
    '${d.day} ${_months[d.month - 1].substring(0, 3)} ${d.year}';

/// e.g. "1 hour 20 min", "45 min"
String formatDuration(Duration d) {
  final totalMinutes = d.inMinutes.abs();
  final h = totalMinutes ~/ 60;
  final m = totalMinutes % 60;
  if (h == 0) return '$m min';
  final hours = h == 1 ? '1 hour' : '$h hours';
  return m == 0 ? hours : '$hours $m min';
}
