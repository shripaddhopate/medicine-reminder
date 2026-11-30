import 'package:flutter/material.dart';

import '../../app_services.dart';
import '../../logic/dose_status.dart';
import '../../models/dose_record.dart';
import '../../utils/date_utils.dart';
import '../theme.dart';
import '../widgets/status_chip.dart';

/// Day-by-day record of what was taken, missed, and when.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late DateTime _day;
  late DateTime _today;
  DateTime? _earliest;
  List<DoseRecord>? _doses;

  @override
  void initState() {
    super.initState();
    _today = dateOnly(widget.services.medicines.now());
    _day = _today;
    _load();
  }

  Future<void> _load() async {
    final day = _day;
    final doses = await widget.services.medicines.loadDay(day);
    final earliest = await widget.services.medicines.doses.earliestDate();
    // Ignore a slow result if the user already moved to another day.
    if (!mounted || day != _day) return;
    setState(() {
      _doses = doses;
      _earliest = earliest;
    });
  }

  void _go(int days) {
    setState(() {
      _day = addDays(_day, days);
      _doses = null;
    });
    _load();
  }

  Future<void> _pick() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: _earliest ?? addDays(_today, -365),
      lastDate: _today,
      helpText: 'Show day',
    );
    if (picked == null) return;
    setState(() {
      _day = dateOnly(picked);
      _doses = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.services.medicines.now();
    final isToday = isSameDay(_day, _today);
    final canGoBack = _earliest == null || _day.isAfter(_earliest!);
    final doses = _doses;

    return Scaffold(
      appBar: AppBar(title: const Text('History')),
      body: Column(
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous day',
                  iconSize: 40,
                  onPressed: canGoBack ? () => _go(-1) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: InkWell(
                    onTap: _pick,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        children: [
                          Text(
                            isToday
                                ? 'Today'
                                : (isSameDay(_day, addDays(_today, -1))
                                    ? 'Yesterday'
                                    : formatLongDate(_day)),
                            style: Theme.of(context).textTheme.titleLarge,
                            textAlign: TextAlign.center,
                          ),
                          Text(formatShortDate(_day),
                              style: const TextStyle(fontSize: 17, color: AppColors.textMuted)),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next day',
                  iconSize: 40,
                  onPressed: isToday ? null : () => _go(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),
          Expanded(
            child: doses == null
                ? const Center(child: CircularProgressIndicator())
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _Summary(doses: doses, now: now),
                      const SizedBox(height: 16),
                      if (doses.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Text('No medicines recorded for this day.',
                              textAlign: TextAlign.center, style: TextStyle(fontSize: 20)),
                        ),
                      for (final d in doses) _HistoryRow(dose: d, now: now),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.doses, required this.now});

  final List<DoseRecord> doses;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final p = DayProgress.of(doses, now);
    if (p.total == 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          _Stat('Taken', p.taken, AppColors.taken),
          _Stat('Missed', p.missed, AppColors.missed),
          _Stat('Total', p.total, AppColors.text),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.color);

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Text('$value',
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: const TextStyle(fontSize: 18, color: AppColors.textMuted)),
          ],
        ),
      );
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.dose, required this.now});

  final DoseRecord dose;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final status = statusOf(dose, now);
    final style = styleFor(status);
    String detail;
    if (dose.isTaken && dose.takenAt != null) {
      final taken = dose.takenAt!;
      detail = 'Taken at ${formatClock(taken)}';
      if (!isSameDay(taken, dose.scheduledDate)) detail += ' on ${formatShortDate(taken)}';
      final delay = taken.difference(dose.scheduledAt);
      if (delay.inMinutes >= 30) detail += '  (${formatDuration(delay)} late)';
    } else if (status == DoseStatus.missed) {
      detail = 'Not taken';
    } else if (status == DoseStatus.upcoming) {
      detail = 'Not yet due';
    } else {
      detail = 'Due now';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: style.color, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  formatReminderTime(dose.scheduledTime),
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
                ),
              ),
              StatusChip(status: status),
            ],
          ),
          const SizedBox(height: 6),
          Text(dose.medicineName, style: Theme.of(context).textTheme.titleLarge),
          Text('${dose.dosage}  ·  ${dose.medicineType.label}',
              style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 6),
          Text(detail,
              style: TextStyle(fontSize: 18, color: style.color, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
