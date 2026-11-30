import 'package:flutter/material.dart';

import '../../logic/dose_status.dart';
import '../../models/dose_record.dart';
import '../../models/medicine.dart';
import '../../utils/date_utils.dart';
import '../theme.dart';
import 'status_chip.dart';

IconData iconForType(MedicineType type) => switch (type) {
      MedicineType.tablet => Icons.medication,
      MedicineType.capsule => Icons.medication_outlined,
      MedicineType.syrup => Icons.medication_liquid,
      MedicineType.other => Icons.healing,
    };

/// One dose in today's schedule.
class DoseCard extends StatelessWidget {
  const DoseCard({
    super.key,
    required this.dose,
    required this.now,
    this.onTaken,
    this.onUndo,
    this.busy = false,
  });

  final DoseRecord dose;
  final DateTime now;
  final VoidCallback? onTaken;
  final VoidCallback? onUndo;

  /// Disables the buttons while a change is being saved (no double taps).
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final status = statusOf(dose, now);
    final style = styleFor(status);
    final text = Theme.of(context).textTheme;
    final showTakeButton = onTaken != null && canMarkTaken(dose, now);

    return Semantics(
      container: true,
      label: '${dose.medicineName}, ${formatReminderTime(dose.scheduledTime)}, ${style.label}',
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: style.color.withValues(alpha: 0.35), width: 1.5),
          boxShadow: const [
            BoxShadow(color: Color(0x12000000), blurRadius: 8, offset: Offset(0, 2)),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 10, color: style.color),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Time + status
                        Row(
                          children: [
                            Icon(Icons.access_time, size: 26, color: style.color),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                formatReminderTime(dose.scheduledTime),
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                  color: style.color,
                                ),
                              ),
                            ),
                            StatusChip(status: status),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Name
                        Row(
                          children: [
                            Icon(iconForType(dose.medicineType),
                                size: 30, color: AppColors.primary),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(dose.medicineName, style: text.headlineSmall),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${dose.dosage}  ·  ${dose.medicineType.label}',
                          style: text.titleMedium,
                        ),
                        if (dose.foodInstructions.trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              const Icon(Icons.restaurant,
                                  size: 22, color: AppColors.textMuted),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(dose.foodInstructions, style: text.bodyLarge),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        _footer(context, status, showTakeButton),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _footer(BuildContext context, DoseStatus status, bool showTakeButton) {
    if (status == DoseStatus.taken) {
      return Row(
        children: [
          const Icon(Icons.check, color: AppColors.taken, size: 26),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              dose.takenAt == null ? 'Taken' : 'Taken at ${formatClock(dose.takenAt!)}',
              style: const TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.taken),
            ),
          ),
          if (onUndo != null)
            TextButton.icon(
              onPressed: busy ? null : onUndo,
              icon: const Icon(Icons.undo),
              label: const Text('Undo'),
            ),
        ],
      );
    }

    final children = <Widget>[];
    if (status == DoseStatus.missed) {
      children.add(Text(
        'Not marked yet. Due ${formatDuration(now.difference(dose.scheduledAt))} ago.',
        style: const TextStyle(fontSize: 18, color: AppColors.missed, fontWeight: FontWeight.w600),
      ));
      children.add(const SizedBox(height: 10));
    }

    if (showTakeButton) {
      children.add(SizedBox(
        width: double.infinity,
        height: 68,
        child: FilledButton(
          onPressed: busy ? null : onTaken,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.taken,
            foregroundColor: Colors.white,
            textStyle: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          child: const Text('I HAVE TAKEN IT ✓'),
        ),
      ));
    } else if (status == DoseStatus.upcoming) {
      children.add(Text(
        'Reminder at ${formatReminderTime(dose.scheduledTime)}',
        style: const TextStyle(fontSize: 18, color: AppColors.textMuted),
      ));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}
