import 'package:flutter/foundation.dart';

import '../data/dose_repository.dart';
import '../data/medicine_repository.dart';
import '../logic/schedule_rules.dart';
import '../models/dose_record.dart';
import '../models/medicine.dart';
import '../utils/date_utils.dart';
import 'reminder_scheduler.dart';
import 'settings_store.dart';

/// The one place where the UI changes data. Every change keeps three things
/// consistent: the medicines table, today's dose records, and the reminders
/// registered with Android.
class MedicineService {
  MedicineService({
    required this.medicines,
    required this.doses,
    required this.settings,
    required this.reminders,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final MedicineRepository medicines;
  final DoseRepository doses;
  final SettingsStore settings;
  final ReminderScheduler reminders;
  final DateTime Function() _clock;

  /// If the app was not opened for a while, missed doses are back-filled for
  /// at most this many days so they appear in history.
  static const maxBackfillDays = 31;

  DateTime now() => _clock();

  /// Makes sure dose rows exist for today, and for any days since the app was
  /// last opened (so missed doses show up in history).
  Future<void> ensureDoseRecords() async {
    final today = dateOnly(now());
    var from = today;
    final lastKey = settings.lastGeneratedDate;
    if (lastKey != null) {
      final last = parseDateKey(lastKey);
      if (last.isBefore(today)) {
        from = addDays(last, 1);
        final earliest = addDays(today, -maxBackfillDays);
        if (from.isBefore(earliest)) from = earliest;
      }
    }
    final all = await medicines.getAll();
    for (var d = from; !d.isAfter(today); d = addDays(d, 1)) {
      await doses.generateForDate(d, all);
    }
    await settings.setLastGeneratedDate(toDateKey(today));
  }

  Future<List<DoseRecord>> loadToday() async {
    await ensureDoseRecords();
    return doses.getForDate(now());
  }

  Future<List<DoseRecord>> loadDay(DateTime date) async {
    final today = dateOnly(now());
    if (!dateOnly(date).isBefore(today)) await ensureDoseRecords();
    return doses.getForDate(date);
  }

  Future<List<Medicine>> allMedicines() => medicines.getAll();

  Future<Medicine> addMedicine(Medicine m) async {
    final ts = now();
    final toSave = m.copyWith(createdAt: ts, updatedAt: ts, isDeleted: false);
    final id = await medicines.insert(toSave);
    final saved = toSave.copyWith(id: id);
    await doses.generateForDate(ts, [saved]);
    await syncReminders();
    return saved;
  }

  Future<void> updateMedicine(Medicine m) async {
    final ts = now();
    final today = dateOnly(ts);
    final saved = m.copyWith(updatedAt: ts);
    await medicines.update(saved);

    if (isMedicineScheduledOn(saved, today)) {
      // Drop today's untaken doses at times that no longer exist,
      // update details on the rest, then add any new times.
      await doses.removeUntakenFrom(
        saved.id!,
        today,
        keepTimes: saved.reminderTimes.map((t) => t.toStorage()).toSet(),
      );
      await doses.refreshDetailsFrom(saved, today);
      await doses.generateForDate(today, [saved]);
    } else {
      // Paused, ended, or starts later: remove today's untaken doses.
      await doses.removeUntakenFrom(saved.id!, today);
    }
    await syncReminders();
  }

  Future<void> setActive(Medicine m, bool active) =>
      updateMedicine(m.copyWith(isActive: active));

  /// Deletes a medicine. Its past records (and anything already taken today)
  /// stay in history.
  Future<void> deleteMedicine(Medicine m) async {
    final ts = now();
    await medicines.softDelete(m.id!, ts);
    await doses.removeUntakenFrom(m.id!, dateOnly(ts));
    await syncReminders();
  }

  /// Returns false if it was already marked (duplicate press).
  Future<bool> markTaken(DoseRecord dose) async {
    final ok = await doses.markTaken(dose.id!, now());
    // Taking a dose before its reminder silences today's reminder for it.
    if (ok) await syncReminders();
    return ok;
  }

  Future<bool> undoTaken(DoseRecord dose) async {
    final ok = await doses.undoTaken(dose.id!);
    if (ok) await syncReminders();
    return ok;
  }

  /// Re-registers every reminder with Android. Never throws: a notification
  /// problem must not stop the user from recording a dose.
  Future<void> syncReminders() async {
    try {
      final ts = now();
      final all = await medicines.getAll();
      final taken = await doses.takenSlotsOn(ts);
      await reminders.syncReminders(medicines: all, takenSlotsToday: taken, now: ts);
    } catch (e, s) {
      debugPrint('Reminder sync failed: $e\n$s');
    }
  }
}
