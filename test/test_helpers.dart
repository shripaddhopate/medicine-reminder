import 'package:medicine_reminder/models/dose_record.dart';
import 'package:medicine_reminder/models/medicine.dart';
import 'package:medicine_reminder/models/reminder_time.dart';

/// Test fixtures. Names are deliberately fake ("Test Med") – never real
/// prescriptions.
Medicine testMedicine({
  int? id = 1,
  String name = 'Test Med',
  List<ReminderTime> times = const [ReminderTime(8, 0), ReminderTime(21, 0)],
  DateTime? start,
  DateTime? end,
  bool active = true,
  bool deleted = false,
  DateTime? createdAt,
  String food = 'After food',
}) {
  final created = createdAt ?? DateTime(2026, 11, 1, 9);
  return Medicine(
    id: id,
    name: name,
    type: MedicineType.tablet,
    dosage: '1 tablet',
    reminderTimes: times,
    foodInstructions: food,
    startDate: start ?? DateTime(2026, 11, 1),
    endDate: end,
    isActive: active,
    isDeleted: deleted,
    createdAt: created,
    updatedAt: created,
  );
}

DoseRecord testDose({
  int id = 1,
  DateTime? date,
  ReminderTime time = const ReminderTime(9, 0),
  bool taken = false,
  DateTime? takenAt,
  String name = 'Test Med',
}) =>
    DoseRecord(
      id: id,
      medicineId: 1,
      scheduledDate: date ?? DateTime(2026, 11, 27),
      scheduledTime: time,
      isTaken: taken,
      takenAt: takenAt,
      medicineName: name,
      medicineType: MedicineType.tablet,
      dosage: '1 tablet',
      foodInstructions: 'After food',
    );
