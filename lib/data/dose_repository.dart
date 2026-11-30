import 'package:sqflite/sqflite.dart';

import '../logic/schedule_rules.dart';
import '../models/dose_record.dart';
import '../models/medicine.dart';
import '../utils/date_utils.dart';

class DoseRepository {
  DoseRepository(this._db);

  final Database _db;

  /// Creates the dose rows for [date]. Safe to call any number of times:
  /// the UNIQUE(medicine_id, scheduled_date, scheduled_time) constraint plus
  /// "INSERT OR IGNORE" means existing rows (and their status) are untouched.
  Future<void> generateForDate(DateTime date, List<Medicine> medicines) async {
    final batch = _db.batch();
    for (final m in medicines) {
      if (m.id == null) continue;
      for (final t in m.reminderTimes) {
        if (!isDoseApplicable(m, date, t)) continue;
        final map = DoseRecord.forMedicine(m, date, t).toMap()..remove('id');
        batch.insert('doses', map, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
    }
    await batch.commit(noResult: true);
  }

  Future<List<DoseRecord>> getForDate(DateTime date) async {
    final rows = await _db.query(
      'doses',
      where: 'scheduled_date = ?',
      whereArgs: [toDateKey(date)],
    );
    final list = rows.map(DoseRecord.fromMap).toList()
      ..sort(DoseRecord.compareBySchedule);
    return list;
  }

  /// Marks a dose as taken. Returns false if it was already taken, so a
  /// double tap can never record it twice or overwrite the first time.
  Future<bool> markTaken(int doseId, DateTime takenAt) async {
    final count = await _db.rawUpdate(
      'UPDATE doses SET status = ?, taken_at = ? WHERE id = ? AND status != ?',
      [DoseRecord.statusTaken, takenAt.toIso8601String(), doseId, DoseRecord.statusTaken],
    );
    return count == 1;
  }

  /// Reverts an accidental confirmation.
  Future<bool> undoTaken(int doseId) async {
    final count = await _db.rawUpdate(
      'UPDATE doses SET status = ?, taken_at = NULL WHERE id = ? AND status = ?',
      [DoseRecord.statusPending, doseId, DoseRecord.statusTaken],
    );
    return count == 1;
  }

  /// Removes NOT-yet-taken doses of a medicine from [fromDate] onwards.
  /// Taken doses are always kept. If [keepTimes] is given, doses at those
  /// times are kept too (used when a medicine's times are edited).
  Future<void> removeUntakenFrom(int medicineId, DateTime fromDate,
      {Set<String>? keepTimes}) async {
    final args = <Object?>[medicineId, toDateKey(fromDate), DoseRecord.statusTaken];
    var where = 'medicine_id = ? AND scheduled_date >= ? AND status != ?';
    if (keepTimes != null && keepTimes.isNotEmpty) {
      where += ' AND scheduled_time NOT IN (${List.filled(keepTimes.length, '?').join(',')})';
      args.addAll(keepTimes);
    }
    await _db.delete('doses', where: where, whereArgs: args);
  }

  /// Updates the copied name/dosage/instructions on not-yet-taken doses from
  /// [fromDate] onwards, after the medicine was edited. Past and taken
  /// records keep what was prescribed at the time.
  Future<void> refreshDetailsFrom(Medicine m, DateTime fromDate) async {
    await _db.update(
      'doses',
      {
        'medicine_name': m.name,
        'medicine_type': m.type.name,
        'dosage': m.dosage,
        'food_instructions': m.foodInstructions,
      },
      where: 'medicine_id = ? AND scheduled_date >= ? AND status != ?',
      whereArgs: [m.id, toDateKey(fromDate), DoseRecord.statusTaken],
    );
  }

  /// "medicineId|HH:mm" for every dose already taken on [date].
  Future<Set<String>> takenSlotsOn(DateTime date) async {
    final rows = await _db.query(
      'doses',
      columns: ['medicine_id', 'scheduled_time'],
      where: 'scheduled_date = ? AND status = ?',
      whereArgs: [toDateKey(date), DoseRecord.statusTaken],
    );
    return rows.map((r) => '${r['medicine_id']}|${r['scheduled_time']}').toSet();
  }

  /// Earliest day that has any record (for history navigation).
  Future<DateTime?> earliestDate() async {
    final rows = await _db.rawQuery('SELECT MIN(scheduled_date) AS d FROM doses');
    final value = rows.isEmpty ? null : rows.first['d'] as String?;
    return value == null ? null : parseDateKey(value);
  }
}
