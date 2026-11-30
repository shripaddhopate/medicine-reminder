// Database + service tests. They run on the computer (not a phone) using the
// desktop SQLite library through sqflite_common_ffi.
// On Linux you may need: sudo apt-get install libsqlite3-dev
import 'package:flutter_test/flutter_test.dart';
import 'package:medicine_reminder/data/app_database.dart';
import 'package:medicine_reminder/data/dose_repository.dart';
import 'package:medicine_reminder/data/medicine_repository.dart';
import 'package:medicine_reminder/logic/dose_status.dart';
import 'package:medicine_reminder/models/medicine.dart';
import 'package:medicine_reminder/models/reminder_time.dart';
import 'package:medicine_reminder/services/medicine_service.dart';
import 'package:medicine_reminder/services/reminder_scheduler.dart';
import 'package:medicine_reminder/services/settings_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'test_helpers.dart';

class FakeScheduler implements ReminderScheduler {
  int calls = 0;
  List<Medicine> lastMedicines = const [];
  Set<String> lastTaken = const {};

  @override
  Future<void> syncReminders({
    required List<Medicine> medicines,
    required Set<String> takenSlotsToday,
    required DateTime now,
  }) async {
    calls++;
    lastMedicines = medicines;
    lastTaken = takenSlotsToday;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late MedicineService service;
  late FakeScheduler scheduler;
  late DateTime clock;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    db = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    scheduler = FakeScheduler();
    clock = DateTime(2026, 11, 27, 7, 0);
    service = MedicineService(
      medicines: MedicineRepository(db.db),
      doses: DoseRepository(db.db),
      settings: SettingsStore(prefs),
      reminders: scheduler,
      clock: () => clock,
    );
  });

  tearDown(() => db.close());

  Future<Medicine> addTwiceDaily() => service.addMedicine(testMedicine(
        id: null,
        start: DateTime(2026, 11, 27),
        times: const [ReminderTime(8, 0), ReminderTime(21, 0)],
      ));

  test('adding a medicine creates today\'s doses once and schedules reminders', () async {
    await addTwiceDaily();
    expect(scheduler.calls, 1);
    final first = await service.loadToday();
    final second = await service.loadToday();
    expect(first.map((d) => d.scheduledTime.toStorage()), ['08:00', '21:00']);
    expect(second.length, 2, reason: 'no duplicate dose records');
  });

  test('mark taken records actual time, blocks duplicates, keeps 9 PM separate', () async {
    await addTwiceDaily();
    clock = DateTime(2026, 11, 27, 8, 20);
    final doses = await service.loadToday();

    expect(await service.markTaken(doses[0]), isTrue);
    expect(await service.markTaken(doses[0]), isFalse, reason: 'second press ignored');

    final after = await service.loadToday();
    expect(after[0].isTaken, isTrue);
    expect(after[0].takenAt, DateTime(2026, 11, 27, 8, 20));
    expect(after[1].isTaken, isFalse, reason: '9 PM dose unaffected');
    expect(scheduler.lastTaken, {'${after[0].medicineId}|08:00'});
  });

  test('undo reverts to not taken', () async {
    await addTwiceDaily();
    final doses = await service.loadToday();
    await service.markTaken(doses[0]);
    expect(await service.undoTaken(doses[0]), isTrue);
    final after = await service.loadToday();
    expect(after[0].isTaken, isFalse);
    expect(after[0].takenAt, isNull);
  });

  test('late confirmation keeps scheduled and actual time separately', () async {
    await addTwiceDaily();
    clock = DateTime(2026, 11, 27, 11, 45);
    final doses = await service.loadToday();
    expect(statusOf(doses[0], clock), DoseStatus.missed);
    await service.markTaken(doses[0]);
    final d = (await service.loadToday())[0];
    expect(d.scheduledAt, DateTime(2026, 11, 27, 8, 0));
    expect(d.takenAt, DateTime(2026, 11, 27, 11, 45));
  });

  test('next day is generated automatically; yesterday is kept as history', () async {
    await addTwiceDaily();
    final today = await service.loadToday();
    await service.markTaken(today[0]);

    clock = DateTime(2026, 11, 28, 7, 30);
    final tomorrow = await service.loadToday();
    expect(tomorrow.length, 2);
    expect(tomorrow.every((d) => !d.isTaken), isTrue);

    final yesterday = await service.loadDay(DateTime(2026, 11, 27));
    expect(yesterday[0].isTaken, isTrue);
    expect(statusOf(yesterday[1], clock), DoseStatus.missed);
  });

  test('days the app was not opened are back-filled (missed doses visible)', () async {
    await addTwiceDaily();
    await service.loadToday();
    clock = DateTime(2026, 12, 1, 9, 0);
    await service.loadToday();
    for (final day in [28, 29, 30]) {
      final doses = await service.doses.getForDate(DateTime(2026, 11, day));
      expect(doses.length, 2, reason: 'Nov $day');
    }
  });

  test('editing times keeps taken doses and history, updates today', () async {
    final m = await addTwiceDaily();
    clock = DateTime(2026, 11, 27, 8, 10);
    final doses = await service.loadToday();
    await service.markTaken(doses[0]);

    await service.updateMedicine(m.copyWith(
      name: 'Renamed Med',
      reminderTimes: const [ReminderTime(8, 0), ReminderTime(14, 0)],
    ));

    final after = await service.loadToday();
    expect(after.map((d) => d.scheduledTime.toStorage()), ['08:00', '14:00']);
    expect(after[0].isTaken, isTrue);
    expect(after[0].medicineName, 'Test Med', reason: 'taken record keeps original details');
    expect(after[1].medicineName, 'Renamed Med');
  });

  test('pausing removes today\'s untaken doses and stops reminders', () async {
    final m = await addTwiceDaily();
    final doses = await service.loadToday();
    await service.markTaken(doses[0]);

    await service.setActive(m, false);
    final after = await service.loadToday();
    expect(after.length, 1);
    expect(after.single.isTaken, isTrue);
    expect(scheduler.lastMedicines.single.isActive, isFalse);

    clock = DateTime(2026, 11, 28, 9);
    expect(await service.loadToday(), isEmpty);
  });

  test('deleting hides the medicine but keeps its history', () async {
    final m = await addTwiceDaily();
    final doses = await service.loadToday();
    await service.markTaken(doses[0]);

    clock = DateTime(2026, 11, 28, 9);
    await service.loadToday();
    await service.deleteMedicine(m);

    expect(await service.allMedicines(), isEmpty);
    expect(await service.loadToday(), isEmpty);
    final history = await service.loadDay(DateTime(2026, 11, 27));
    expect(history.length, 2);
    expect(history[0].isTaken, isTrue);
  });

  test('medicine added in the afternoon does not show the morning dose as missed', () async {
    clock = DateTime(2026, 11, 27, 15, 0);
    await addTwiceDaily();
    final doses = await service.loadToday();
    expect(doses.map((d) => d.scheduledTime.toStorage()), ['21:00']);
  });

  test('end date stops dose generation', () async {
    await service.addMedicine(testMedicine(
      id: null,
      start: DateTime(2026, 11, 27),
      end: DateTime(2026, 11, 28),
      times: const [ReminderTime(9, 0)],
    ));
    expect((await service.loadToday()).length, 1);
    clock = DateTime(2026, 11, 28, 8);
    expect((await service.loadToday()).length, 1);
    clock = DateTime(2026, 11, 29, 8);
    expect(await service.loadToday(), isEmpty);
  });
}
