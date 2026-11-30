/// A time of day (hour + minute) at which a medicine should be taken.
///
/// Kept free of Flutter imports so the scheduling logic can be unit tested
/// with plain Dart.
class ReminderTime implements Comparable<ReminderTime> {
  const ReminderTime(this.hour, this.minute);

  final int hour;
  final int minute;

  /// Parses the storage format `HH:mm` (24-hour clock).
  factory ReminderTime.parse(String value) {
    final parts = value.trim().split(':');
    if (parts.length != 2) {
      throw FormatException('Invalid time "$value"');
    }
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      throw FormatException('Invalid time "$value"');
    }
    return ReminderTime(h, m);
  }

  /// Parses a comma separated list such as `08:00,21:00`.
  /// The result is sorted and has no duplicates.
  static List<ReminderTime> parseList(String value) {
    if (value.trim().isEmpty) return const [];
    return normalize(value.split(',').map(ReminderTime.parse));
  }

  /// Sorts and removes duplicates.
  static List<ReminderTime> normalize(Iterable<ReminderTime> times) {
    final list = times.toSet().toList()..sort();
    return list;
  }

  static String listToStorage(Iterable<ReminderTime> times) =>
      normalize(times).map((t) => t.toStorage()).join(',');

  String toStorage() =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  int get minutesOfDay => hour * 60 + minute;

  /// This time on the given calendar date (local time).
  DateTime onDate(DateTime date) =>
      DateTime(date.year, date.month, date.day, hour, minute);

  @override
  int compareTo(ReminderTime other) => minutesOfDay.compareTo(other.minutesOfDay);

  @override
  bool operator ==(Object other) =>
      other is ReminderTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);

  @override
  String toString() => toStorage();
}
