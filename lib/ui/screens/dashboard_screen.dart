import 'dart:async';

import 'package:flutter/material.dart';

import '../../app_services.dart';
import '../../logic/dose_status.dart';
import '../../models/dose_record.dart';
import '../../utils/date_utils.dart';
import '../theme.dart';
import '../widgets/dose_card.dart';
import '../widgets/progress_card.dart';
import 'history_screen.dart';
import 'medicine_form_screen.dart';
import 'medicines_list_screen.dart';
import 'reminder_settings_screen.dart';

/// The one main screen: today's progress and today's medicines.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> with WidgetsBindingObserver {
  List<DoseRecord> _doses = const [];
  bool _loading = true;
  String? _error;
  late DateTime _now;
  late String _dayKey;
  Timer? _ticker;
  final Set<int> _busy = {};

  AppServices get _s => widget.services;

  @override
  void initState() {
    super.initState();
    _now = _s.medicines.now();
    _dayKey = toDateKey(_now);
    WidgetsBinding.instance.addObserver(this);
    _load(syncReminders: true);
    // Refresh statuses (upcoming → pending → missed) and roll over at midnight.
    // This timer only updates the screen; reminders do not depend on it.
    _ticker = Timer.periodic(const Duration(seconds: 30), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAskPermissions());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Also rebuilds reminders, which picks up time-zone changes.
      _load(syncReminders: true);
    }
  }

  void _tick() {
    if (!mounted) return;
    final now = _s.medicines.now();
    if (toDateKey(now) != _dayKey) {
      _load(syncReminders: true);
    } else {
      setState(() => _now = now);
    }
  }

  Future<void> _load({bool syncReminders = false}) async {
    try {
      final doses = await _s.medicines.loadToday();
      if (!mounted) return;
      final now = _s.medicines.now();
      setState(() {
        _doses = doses;
        _now = now;
        _dayKey = toDateKey(now);
        _loading = false;
        _error = null;
      });
      if (syncReminders) await _s.medicines.syncReminders();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load medicines. Please close and reopen the app.';
      });
      debugPrint('Load failed: $e');
    }
  }

  Future<void> _maybeAskPermissions() async {
    if (_s.settings.permissionsAsked || !mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.notifications_active, size: 48, color: AppColors.primary),
        title: const Text('Allow reminders'),
        content: const Text(
          'This app needs permission to show reminders, so it can tell you '
          'when it is time to take your medicine.\n\nOn the next screen, '
          'please tap "Allow".',
          style: TextStyle(fontSize: 20),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    await _s.settings.setPermissionsAsked();
    try {
      await _s.notifications.requestPermissions();
    } catch (e) {
      debugPrint('Permission request failed: $e');
    }
    await _s.medicines.syncReminders();
  }

  Future<void> _markTaken(DoseRecord dose) async {
    if (_busy.contains(dose.id)) return;
    setState(() => _busy.add(dose.id!));
    bool ok = false;
    try {
      ok = await _s.medicines.markTaken(dose);
    } finally {
      _busy.remove(dose.id);
    }
    await _load();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    if (ok) {
      messenger.showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        backgroundColor: AppColors.taken,
        content: Text('${dose.medicineName} marked as taken.'),
        action: SnackBarAction(
          label: 'UNDO',
          textColor: Colors.white,
          onPressed: () => _undo(dose, confirm: false),
        ),
      ));
    } else {
      messenger.showSnackBar(SnackBar(
        content: Text('${dose.medicineName} was already marked as taken.'),
      ));
    }
  }

  Future<void> _undo(DoseRecord dose, {bool confirm = true}) async {
    if (confirm) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Undo?'),
          content: Text(
            'Mark ${dose.medicineName} (${formatReminderTime(dose.scheduledTime)}) '
            'as NOT taken?',
            style: const TextStyle(fontSize: 20),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('No, keep it'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Yes, undo'),
            ),
          ],
        ),
      );
      if (yes != true) return;
    }
    await _s.medicines.undoTaken(dose);
    await _load();
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final progress = DayProgress.of(_doses, _now);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Today\'s Medicines'),
            Text(
              formatLongDate(_now),
              style: const TextStyle(fontSize: 18, color: AppColors.textMuted),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Reminder settings',
            icon: const Icon(Icons.settings),
            onPressed: () => _open(ReminderSettingsScreen(services: _s)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => _load(syncReminders: true),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(_error!,
                          style: const TextStyle(fontSize: 20, color: AppColors.missed)),
                    ),
                  ProgressCard(progress: progress),
                  const SizedBox(height: 24),
                  Text('Schedule', style: text.titleLarge),
                  const SizedBox(height: 12),
                  if (_doses.isEmpty) _EmptyState(onAdd: _addMedicine),
                  for (final dose in _doses)
                    DoseCard(
                      key: ValueKey(dose.id),
                      dose: dose,
                      now: _now,
                      busy: _busy.contains(dose.id),
                      onTaken: () => _markTaken(dose),
                      onUndo: () => _undo(dose),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => _open(MedicinesListScreen(services: _s)),
                    icon: const Icon(Icons.list_alt, size: 28),
                    label: const Text('My medicines (edit / delete)'),
                  ),
                ],
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _addMedicine,
                  icon: const Icon(Icons.add, size: 30),
                  label: const Text('Add medicine'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _open(HistoryScreen(services: _s)),
                  icon: const Icon(Icons.history, size: 30),
                  label: const Text('History'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _addMedicine() => _open(MedicineFormScreen(services: _s));
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          const Icon(Icons.medication_outlined, size: 64, color: AppColors.upcoming),
          const SizedBox(height: 12),
          const Text(
            'No medicines scheduled for today.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tap "Add medicine" to add one from the doctor\'s prescription.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Add medicine'),
          ),
        ],
      ),
    );
  }
}
