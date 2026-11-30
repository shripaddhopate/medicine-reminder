import '../utils/date_utils.dart';
import 'medicine.dart';
import 'reminder_time.dart';

/// One scheduled dose of one medicine on one day (e.g. "Metformin, 27 Nov, 21:00").
///
/// Name, type, dosage and food instructions are copied from the medicine when
/// the record is created. That way, editing or deleting a medicine later does
/// not rewrite history.
class DoseRecord {
  const DoseRecord({
    this.id,
    required this.medicineId,
    required this.scheduledDate,
    required this.scheduledTime,
    this.isTaken = false,
    this.takenAt,
    required this.medicineName,
    required this.medicineType,
    required this.dosage,
    this.foodInstructions = '',
  });

  static const statusPending = 'pending';
  static const statusTaken = 'taken';

  final int? id;
  final int medicineId;
  final DateTime scheduledDate;
  final ReminderTime scheduledTime;
  final bool isTaken;

  /// The actual time the user confirmed taking it (separate from the schedule).
  final DateTime? takenAt;

  final String medicineName;
  final MedicineType medicineType;
  final String dosage;
  final String foodInstructions;

  DateTime get scheduledAt => scheduledTime.onDate(scheduledDate);

  /// Key that identifies a dose slot within a day: "medicineId|HH:mm".
  String get slotKey => slotKeyFor(medicineId, scheduledTime);

  static String slotKeyFor(int medicineId, ReminderTime time) =>
      '$medicineId|${time.toStorage()}';

  factory DoseRecord.forMedicine(Medicine m, DateTime date, ReminderTime time) {
    return DoseRecord(
      medicineId: m.id!,
      scheduledDate: dateOnly(date),
      scheduledTime: time,
      medicineName: m.name,
      medicineType: m.type,
      dosage: m.dosage,
      foodInstructions: m.foodInstructions,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'medicine_id': medicineId,
        'scheduled_date': toDateKey(scheduledDate),
        'scheduled_time': scheduledTime.toStorage(),
        'status': isTaken ? statusTaken : statusPending,
        'taken_at': takenAt?.toIso8601String(),
        'medicine_name': medicineName,
        'medicine_type': medicineType.name,
        'dosage': dosage,
        'food_instructions': foodInstructions,
      };

  factory DoseRecord.fromMap(Map<String, Object?> map) {
    final takenAt = map['taken_at'] as String?;
    return DoseRecord(
      id: map['id'] as int?,
      medicineId: map['medicine_id'] as int,
      scheduledDate: parseDateKey(map['scheduled_date'] as String),
      scheduledTime: ReminderTime.parse(map['scheduled_time'] as String),
      isTaken: map['status'] == statusTaken,
      takenAt: takenAt == null ? null : DateTime.parse(takenAt),
      medicineName: map['medicine_name'] as String,
      medicineType: MedicineType.fromStorage(map['medicine_type'] as String?),
      dosage: map['dosage'] as String,
      foodInstructions: map['food_instructions'] as String? ?? '',
    );
  }

  /// Sort by scheduled time, then by name.
  static int compareBySchedule(DoseRecord a, DoseRecord b) {
    final c = a.scheduledAt.compareTo(b.scheduledAt);
    if (c != 0) return c;
    return a.medicineName.toLowerCase().compareTo(b.medicineName.toLowerCase());
  }
}
