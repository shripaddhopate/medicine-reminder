import 'package:flutter/material.dart';

import '../../logic/dose_status.dart';
import '../theme.dart';

/// "Today's progress": total / taken / left, plus a progress bar.
class ProgressCard extends StatelessWidget {
  const ProgressCard({super.key, required this.progress});

  final DayProgress progress;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final allDone = progress.total > 0 && progress.remaining == 0;
    final String headline;
    if (progress.total == 0) {
      headline = 'No medicines today';
    } else if (allDone) {
      headline = 'All done for today!';
    } else {
      headline = '${progress.taken} of ${progress.total} taken';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                allDone ? Icons.celebration : Icons.medication,
                size: 34,
                color: allDone ? AppColors.taken : AppColors.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(headline, style: text.headlineSmall),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress.fraction,
              minHeight: 18,
              backgroundColor: AppColors.upcomingBg,
              color: AppColors.taken,
              semanticsLabel: 'Today\'s progress',
              semanticsValue: '${progress.taken} of ${progress.total} taken',
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _Count(label: 'Total', value: progress.total, color: AppColors.text),
              _Count(label: 'Taken', value: progress.taken, color: AppColors.taken),
              _Count(
                label: 'Left',
                value: progress.remaining,
                color: progress.remaining == 0 ? AppColors.upcoming : AppColors.pending,
              ),
            ],
          ),
          if (progress.missed > 0) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.error, color: AppColors.missed, size: 24),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    progress.missed == 1
                        ? '1 medicine is overdue'
                        : '${progress.missed} medicines are overdue',
                    style: const TextStyle(
                        fontSize: 19, color: AppColors.missed, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.label, required this.value, required this.color});

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            '$value',
            style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: color),
          ),
          Text(label, style: const TextStyle(fontSize: 18, color: AppColors.textMuted)),
        ],
      ),
    );
  }
}
