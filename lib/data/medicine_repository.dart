import 'package:sqflite/sqflite.dart';

import '../models/medicine.dart';

class MedicineRepository {
  MedicineRepository(this._db);

  final Database _db;

  Future<int> insert(Medicine m) {
    final map = m.toMap()..remove('id');
    return _db.insert('medicines', map);
  }

  Future<void> update(Medicine m) async {
    if (m.id == null) throw ArgumentError('Medicine has no id');
    await _db.update('medicines', m.toMap(), where: 'id = ?', whereArgs: [m.id]);
  }

  /// Hides the medicine and stops its schedule, but keeps the row so that
  /// past dose history still makes sense.
  Future<void> softDelete(int id, DateTime now) async {
    await _db.update(
      'medicines',
      {'is_deleted': 1, 'is_active': 0, 'updated_at': now.toIso8601String()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Medicine?> getById(int id) async {
    final rows = await _db.query('medicines', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Medicine.fromMap(rows.first);
  }

  /// All medicines that are not deleted (active and inactive), by name.
  Future<List<Medicine>> getAll() async {
    final rows = await _db.query(
      'medicines',
      where: 'is_deleted = 0',
      orderBy: 'name COLLATE NOCASE',
    );
    return rows.map(Medicine.fromMap).toList();
  }
}
