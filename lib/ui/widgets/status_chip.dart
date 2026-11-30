import 'package:flutter/material.dart';

import '../../logic/dose_status.dart';
import '../theme.dart';

/// Coloured label with icon + text (never colour alone).
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.status});

  final DoseStatus status;

  @override
  Widget build(BuildContext context) {
    final s = styleFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: s.background,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: s.color, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(s.icon, color: s.color, size: 22),
          const SizedBox(width: 6),
          Text(
            s.label,
            style: TextStyle(
              color: s.color,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
