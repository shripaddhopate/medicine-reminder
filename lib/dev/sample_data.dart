import '../models/medicine.dart';
import '../models/reminder_time.dart';

/// SAMPLE DATA FOR UI TESTING ONLY.
///
/// These are made-up example entries used to check the layout. They are NOT
/// a prescription and must never be used as medical guidance. They can only be
/// loaded from a debug build (see Reminder settings screen).
List<Medicine> sampleMedicines(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  Medicine make(String name, MedicineType type, String dosage, List<ReminderTime> times,
          String food) =>
      Medicine(
        name: '[TEST] $name',
        type: type,
        dosage: dosage,
        reminderTimes: times,
        foodInstructions: food,
        notes: 'Sample entry for testing the app. Not a prescription.',
        startDate: today,
        createdAt: now,
        updatedAt: now,
      );

  return [
    make('Sample Tablet A', MedicineType.tablet, '1 tablet',
        const [ReminderTime(8, 0), ReminderTime(20, 0)], FoodInstructions.afterFood),
    make('Sample Capsule B', MedicineType.capsule, '1 capsule',
        const [ReminderTime(13, 30)], FoodInstructions.withFood),
    make('Sample Syrup C', MedicineType.syrup, '5 ml',
        const [ReminderTime(21, 30)], 'After dinner'),
    make('Sample Tablet D', MedicineType.tablet, '1 tablet',
        const [ReminderTime(7, 0)], FoodInstructions.beforeFood),
  ];
}
