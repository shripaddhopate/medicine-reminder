import '../utils/date_utils.dart';
import 'reminder_time.dart';

enum MedicineType {
  tablet,
  capsule,
  syrup,
  other;

  String get label => switch (this) {
        MedicineType.tablet => 'Tablet',
        MedicineType.capsule => 'Capsule',
        MedicineType.syrup => 'Syrup',
        MedicineType.other => 'Other',
      };

  static MedicineType fromStorage(String? value) => MedicineType.values
      .firstWhere((e) => e.name == value, orElse: () => MedicineType.other);
}

/// Preset food instructions. The user may also type their own text
/// (e.g. "After breakfast"), so the stored value is free text.
class FoodInstructions {
  static const beforeFood = 'Before food';
  static const afterFood = 'After food';
  static const withFood = 'With food';
  static const presets = [beforeFood, afterFood, withFood];
}

/// A medicine as prescribed by the doctor. Individual daily doses are stored
/// separately as [DoseRecord]s.
class Medicine {
  const Medicine({
    this.id,
    required this.name,
    required this.type,
    required this.dosage,
    required this.reminderTimes,
    this.foodInstructions = '',
    this.notes = '',
    required this.startDate,
    this.endDate,
    this.isActive = true,
    this.isDeleted = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String name;
  final MedicineType type;
  final String dosage;

  /// Sorted, without duplicates.
  final List<ReminderTime> reminderTimes;
  final String foodInstructions;
  final String notes;

  /// Calendar dates (time part is ignored).
  final DateTime startDate;
  final DateTime? endDate;

  final bool isActive;

  /// Deleted medicines are hidden but kept so that history stays readable.
  final bool isDeleted;
  final DateTime createdAt;
  final DateTime updatedAt;

  Medicine copyWith({
    int? id,
    String? name,
    MedicineType? type,
    String? dosage,
    List<ReminderTime>? reminderTimes,
    String? foodInstructions,
    String? notes,
    DateTime? startDate,
    DateTime? endDate,
    bool clearEndDate = false,
    bool? isActive,
    bool? isDeleted,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Medicine(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      dosage: dosage ?? this.dosage,
      reminderTimes: reminderTimes ?? this.reminderTimes,
      foodInstructions: foodInstructions ?? this.foodInstructions,
      notes: notes ?? this.notes,
      startDate: startDate ?? this.startDate,
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      isActive: isActive ?? this.isActive,
      isDeleted: isDeleted ?? this.isDeleted,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'type': type.name,
        'dosage': dosage,
        'reminder_times': ReminderTime.listToStorage(reminderTimes),
        'food_instructions': foodInstructions,
        'notes': notes,
        'start_date': toDateKey(startDate),
        'end_date': endDate == null ? null : toDateKey(endDate!),
        'is_active': isActive ? 1 : 0,
        'is_deleted': isDeleted ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
        'updated_at': updatedAt.toIso8601String(),
      };

  factory Medicine.fromMap(Map<String, Object?> map) {
    final endDate = map['end_date'] as String?;
    return Medicine(
      id: map['id'] as int?,
      name: map['name'] as String,
      type: MedicineType.fromStorage(map['type'] as String?),
      dosage: map['dosage'] as String,
      reminderTimes: ReminderTime.parseList(map['reminder_times'] as String? ?? ''),
      foodInstructions: map['food_instructions'] as String? ?? '',
      notes: map['notes'] as String? ?? '',
      startDate: parseDateKey(map['start_date'] as String),
      endDate: (endDate == null || endDate.isEmpty) ? null : parseDateKey(endDate),
      isActive: (map['is_active'] as int? ?? 1) == 1,
      isDeleted: (map['is_deleted'] as int? ?? 0) == 1,
      createdAt: DateTime.parse(map['created_at'] as String),
      updatedAt: DateTime.parse(map['updated_at'] as String),
    );
  }
}
