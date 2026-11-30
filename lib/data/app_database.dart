import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Opens the local SQLite database and creates the schema.
///
/// Two tables:
///  * `medicines` – what the doctor prescribed (one row per medicine).
///  * `doses`     – one row per scheduled dose per day, holding its status and
///                  the actual time it was taken. Rows are never deleted once
///                  taken, so history is preserved.
class AppDatabase {
  AppDatabase._(this.db);

  final Database db;

  static const fileName = 'medicine_reminder.db';
  static const schemaVersion = 1;

  /// [factory] and [path] are only used by tests (desktop FFI database).
  static Future<AppDatabase> open({DatabaseFactory? factory, String? path}) async {
    final options = OpenDatabaseOptions(
      version: schemaVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
    );
    if (factory != null) {
      final db = await factory.openDatabase(
        path ?? p.join(await factory.getDatabasesPath(), fileName),
        options: options,
      );
      return AppDatabase._(db);
    }
    final dbPath = path ?? p.join(await getDatabasesPath(), fileName);
    final db = await openDatabase(
      dbPath,
      version: schemaVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
    );
    return AppDatabase._(db);
  }

  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE medicines (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        dosage TEXT NOT NULL,
        reminder_times TEXT NOT NULL,
        food_instructions TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        start_date TEXT NOT NULL,
        end_date TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE doses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        medicine_id INTEGER NOT NULL REFERENCES medicines(id),
        scheduled_date TEXT NOT NULL,
        scheduled_time TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        taken_at TEXT,
        medicine_name TEXT NOT NULL,
        medicine_type TEXT NOT NULL,
        dosage TEXT NOT NULL,
        food_instructions TEXT NOT NULL DEFAULT '',
        UNIQUE (medicine_id, scheduled_date, scheduled_time)
      )
    ''');
    batch.execute('CREATE INDEX idx_doses_date ON doses (scheduled_date)');
    await batch.commit(noResult: true);
  }

  Future<void> close() => db.close();
}
