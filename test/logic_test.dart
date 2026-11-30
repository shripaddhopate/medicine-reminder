import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_reminder/logic/dose_status.dart';
import 'package:medicine_reminder/logic/reminder_plan.dart';
import 'package:medicine_reminder/logic/reminder_text.dart';
import 'package:medicine_reminder/logic/schedule_rules.dart';
import 'package:medicine_reminder/models/dose_record.dart';
import 'package:medicine_reminder/models/medicine.dart';
import 'package:medicine_reminder/models/reminder_time.dart';
import 'package:medicine_reminder/utils/date_utils.dart';

import 'test_helpers.dart';

void main() {
  group('ReminderTime', () {
    test('parses, formats and sorts', () {
      expect(ReminderTime.parse('08:05'), const ReminderTime(8, 5));
      expect(const ReminderTime(21, 0).toStorage(), '21:00');
      expect(ReminderTime.parseList('21:00,08:00,08:00'),
          const [ReminderTime(8, 0), ReminderTime(21, 0)]);
      expect(ReminderTime.parseList(''), isEmpty);
    });

    test('rejects invalid values', () {
      expect(() => ReminderTime.parse('25:00'), throwsFormatException);
      expect(() => ReminderTime.parse('8'), throwsFormatException);
      expect(() => ReminderTime.parse('ab:cd'), throwsFormatException);
    });
  });

  group('date utils', () {
    test('date keys round-trip', () {
      final d = DateTime(2026, 3, 7);
      expect(toDateKey(d), '2026-03-07');
      expect(parseDateKey('2026-03-07'), d);
    });

    test('addDays crosses month/year boundaries', () {
      expect(addDays(DateTime(2026, 12, 31), 1), DateTime(2027, 1, 1));
      expect(addDays(DateTime(2026, 3, 1), -1), DateTime(2026, 2, 28));
      expect(daysBetween(DateTime(2026, 11, 28), DateTime(2026, 12, 2)), 4);
    });

    test('12-hour formatting', () {
      expect(formatHourMinute(0, 5), '12:05 AM');
      expect(formatHourMinute(12, 0), '12:00 PM');
      expect(formatHourMinute(21, 30), '9:30 PM');
      expect(formatLongDate(DateTime(2026, 11, 27)), 'Friday, 27 November');
      expect(formatDuration(const Duration(minutes: 135)), '2 hours 15 min');
      expect(formatDuration(const Duration(minutes: 45)), '45 min');
    });
  });

  group('dose status', () {
    final day = DateTime(2026, 11, 27);
    final dose = testDose(date: day, time: const ReminderTime(9, 0));

    test('upcoming before time, button only within 60 minutes', () {
      expect(statusOf(dose, DateTime(2026, 11, 27, 7, 30)), DoseStatus.upcoming);
      expect(canMarkTaken(dose, DateTime(2026, 11, 27, 7, 30)), isFalse);
      expect(canMarkTaken(dose, DateTime(2026, 11, 27, 8, 15)), isTrue);
    });

    test('pending from scheduled time up to 2 hours', () {
      expect(statusOf(dose, DateTime(2026, 11, 27, 9, 0)), DoseStatus.pending);
      expect(statusOf(dose, DateTime(2026, 11, 27, 11, 0)), DoseStatus.pending);
      expect(canMarkTaken(dose, DateTime(2026, 11, 27, 9, 30)), isTrue);
    });

    test('missed after 2 hours, still recordable today', () {
      final now = DateTime(2026, 11, 27, 11, 1);
      expect(statusOf(dose, now), DoseStatus.missed);
      expect(canMarkTaken(dose, now), isTrue);
    });

    test('previous day not taken is missed and not recordable from dashboard', () {
      final now = DateTime(2026, 11, 28, 6, 0);
      expect(statusOf(dose, now), DoseStatus.missed);
      expect(canMarkTaken(dose, now), isFalse);
    });

    test('taken stays taken', () {
      final t = testDose(date: day, taken: true, takenAt: DateTime(2026, 11, 27, 9, 5));
      expect(statusOf(t, DateTime(2026, 11, 27, 23)), DoseStatus.taken);
      expect(canMarkTaken(t, DateTime(2026, 11, 27, 9, 10)), isFalse);
    });

    test('progress counts', () {
      final now = DateTime(2026, 11, 27, 12, 0);
      final doses = [
        testDose(id: 1, time: const ReminderTime(8, 0), taken: true),
        testDose(id: 2, time: const ReminderTime(9, 0)), // missed
        testDose(id: 3, time: const ReminderTime(21, 0)), // upcoming
      ];
      final p = DayProgress.of(doses, now);
      expect(p.total, 3);
      expect(p.taken, 1);
      expect(p.remaining, 2);
      expect(p.missed, 1);
    });
  });

  group('schedule rules', () {
    test('respects start, end, active and deleted', () {
      final m = testMedicine(start: DateTime(2026, 11, 10), end: DateTime(2026, 11, 20));
      expect(isMedicineScheduledOn(m, DateTime(2026, 11, 9)), isFalse);
      expect(isMedicineScheduledOn(m, DateTime(2026, 11, 10)), isTrue);
      expect(isMedicineScheduledOn(m, DateTime(2026, 11, 20, 23, 59)), isTrue);
      expect(isMedicineScheduledOn(m, DateTime(2026, 11, 21)), isFalse);
      expect(isMedicineScheduledOn(testMedicine(active: false), DateTime(2026, 11, 15)), isFalse);
      expect(isMedicineScheduledOn(testMedicine(deleted: true), DateTime(2026, 11, 15)), isFalse);
    });

    test('on the day a medicine is added, long-past times are skipped', () {
      final m = testMedicine(createdAt: DateTime(2026, 11, 27, 15, 0));
      final day = DateTime(2026, 11, 27);
      expect(isDoseApplicable(m, day, const ReminderTime(8, 0)), isFalse);
      expect(isDoseApplicable(m, day, const ReminderTime(14, 30)), isTrue); // grace
      expect(isDoseApplicable(m, day, const ReminderTime(21, 0)), isTrue);
      expect(isDoseApplicable(m, DateTime(2026, 11, 26), const ReminderTime(21, 0)), isFalse);
      expect(isDoseApplicable(m, DateTime(2026, 11, 28), const ReminderTime(8, 0)), isTrue);
    });
  });

  group('reminder text', () {
    test('matches the requested style', () {
      expect(
        reminderBody(medicineName: 'Medicine A', dosage: '1 tablet', foodInstructions: 'After breakfast'),
        "It's time to take Medicine A – 1 tablet, after breakfast.",
      );
      expect(
        reminderBody(medicineName: 'Medicine A', dosage: '5 ml', foodInstructions: ''),
        "It's time to take Medicine A – 5 ml.",
      );
    });
  });

  group('reminder plan', () {
    final now = DateTime(2026, 11, 27, 10, 0);

    test('remaining time today + daily repeating from tomorrow', () {
      final plan = buildReminderPlan(medicines: [testMedicine()], now: now);
      expect(plan.length, 3);
      expect(plan[0].fireAt, DateTime(2026, 11, 27, 21, 0));
      expect(plan[0].repeatsDaily, isFalse);
      expect(plan[1].fireAt, DateTime(2026, 11, 28, 8, 0));
      expect(plan[1].repeatsDaily, isTrue);
      expect(plan[2].fireAt, DateTime(2026, 11, 28, 21, 0));
      expect(plan[2].repeatsDaily, isTrue);
      expect(plan[0].body, contains('1 tablet'));
    });

    test('a dose already taken early does not get today\'s reminder', () {
      final plan = buildReminderPlan(
        medicines: [testMedicine()],
        now: now,
        takenSlotsToday: {DoseRecord.slotKeyFor(1, const ReminderTime(21, 0))},
      );
      expect(plan.where((r) => isSameDay(r.fireAt, now)), isEmpty);
      expect(plan.length, 2);
    });

    test('9 AM taken does not affect 9 PM', () {
      final m = testMedicine(times: const [ReminderTime(9, 0), ReminderTime(21, 0)]);
      final plan = buildReminderPlan(
        medicines: [m],
        now: DateTime(2026, 11, 27, 8, 50),
        takenSlotsToday: {DoseRecord.slotKeyFor(1, const ReminderTime(9, 0))},
      );
      final today = plan.where((r) => isSameDay(r.fireAt, now)).toList();
      expect(today.length, 1);
      expect(today.single.time, const ReminderTime(21, 0));
    });

    test('near end date uses one-off reminders that stop on the end date', () {
      final m = testMedicine(times: const [ReminderTime(8, 0)], end: DateTime(2026, 11, 30));
      final plan = buildReminderPlan(medicines: [m], now: now);
      expect(plan.map((r) => r.fireAt).toList(), [
        DateTime(2026, 11, 28, 8),
        DateTime(2026, 11, 29, 8),
        DateTime(2026, 11, 30, 8),
      ]);
      expect(plan.every((r) => !r.repeatsDaily), isTrue);
    });

    test('far end date uses a repeating reminder', () {
      final m = testMedicine(times: const [ReminderTime(8, 0)], end: DateTime(2027, 3, 1));
      final plan = buildReminderPlan(medicines: [m], now: now);
      expect(plan.length, 1);
      expect(plan.single.repeatsDaily, isTrue);
    });

    test('future start date starts on that date', () {
      final m = testMedicine(times: const [ReminderTime(8, 0)], start: DateTime(2026, 12, 10));
      final plan = buildReminderPlan(medicines: [m], now: now);
      expect(plan.single.fireAt, DateTime(2026, 12, 10, 8));
      expect(plan.single.repeatsDaily, isTrue);
    });

    test('inactive, deleted, ended and unsaved medicines get nothing', () {
      final plan = buildReminderPlan(medicines: [
        testMedicine(active: false),
        testMedicine(id: 2, deleted: true),
        testMedicine(id: 3, end: DateTime(2026, 11, 26)),
        testMedicine(id: null),
      ], now: now);
      expect(plan, isEmpty);
    });

    test('ending today only gets today\'s remaining reminder', () {
      final m = testMedicine(end: DateTime(2026, 11, 27));
      final plan = buildReminderPlan(medicines: [m], now: now);
      expect(plan.length, 1);
      expect(plan.single.fireAt, DateTime(2026, 11, 27, 21));
    });

    test('respects the alarm limit', () {
      final meds = [
        for (var i = 1; i <= 10; i++)
          testMedicine(id: i, times: const [ReminderTime(8, 0)], end: DateTime(2026, 12, 7)),
      ];
      final plan = buildReminderPlan(medicines: meds, now: now, limit: 25);
      expect(plan.length, 25);
      // Earliest reminders are kept.
      expect(plan.first.fireAt, DateTime(2026, 11, 28, 8));
    });

    test('medicine types have labels', () {
      expect(MedicineType.values.map((t) => t.label), ['Tablet', 'Capsule', 'Syrup', 'Other']);
      expect(MedicineType.fromStorage('unknown'), MedicineType.other);
    });
  });
}
