import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app_services.dart';
import '../../dev/sample_data.dart';
import '../theme.dart';

/// Shows whether reminders can work reliably on this phone, with buttons to
/// fix each setting, plus test reminders.
class ReminderSettingsScreen extends StatefulWidget {
  const ReminderSettingsScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<ReminderSettingsScreen> createState() => _ReminderSettingsScreenState();
}

class _ReminderSettingsScreenState extends State<ReminderSettingsScreen>
    with WidgetsBindingObserver {
  bool? _notifications;
  bool? _exact;
  bool? _battery;
  int? _pending;

  AppServices get _s => widget.services;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // User comes back from a system settings page.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    bool? n, e, b;
    int? p;
    try {
      n = await _s.notifications.notificationsEnabled();
      e = await _s.notifications.exactAlarmsAllowed();
      b = await _s.system.isIgnoringBatteryOptimizations();
      await _s.medicines.syncReminders();
      p = await _s.notifications.pendingCount();
    } catch (err) {
      debugPrint('Settings refresh failed: $err');
    }
    if (!mounted) return;
    setState(() {
      _notifications = n;
      _exact = e;
      _battery = b;
      _pending = p;
    });
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _loadSamples() async {
    for (final m in sampleMedicines(_s.medicines.now())) {
      await _s.medicines.addMedicine(m);
    }
    if (!mounted) return;
    _toast('Sample [TEST] medicines added. Delete them before real use.');
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Reminder settings')),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('For reminders to work, all three should be green.',
                style: text.bodyLarge),
            const SizedBox(height: 16),
            _CheckTile(
              title: 'Notifications allowed',
              ok: _notifications,
              fixLabel: 'Allow',
              onFix: () async {
                await _s.notifications.requestPermissions();
                if (await _s.notifications.notificationsEnabled() == false) {
                  await _s.system.openNotificationSettings();
                }
                _refresh();
              },
            ),
            _CheckTile(
              title: 'Reminders on exact time',
              ok: _exact,
              fixLabel: 'Allow',
              onFix: () async {
                await _s.notifications.requestExactAlarms();
                _refresh();
              },
            ),
            _CheckTile(
              title: 'Battery saver will not block reminders',
              ok: _battery,
              fixLabel: 'Fix',
              onFix: () async {
                final opened = await _s.system.openBatteryOptimizationSettings();
                if (!opened && mounted) _toast('Please open Settings › Apps › Medicine Reminder › Battery.');
              },
            ),
            const SizedBox(height: 8),
            if (_pending != null)
              Text('Reminders scheduled: $_pending', style: text.bodyMedium),
            const SizedBox(height: 24),
            Text('Test reminders', style: text.titleLarge),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () async {
                await _s.notifications.showTestNow();
              },
              icon: const Icon(Icons.notifications),
              label: const Text('Show a test reminder now'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () async {
                await _s.notifications.scheduleTestInOneMinute();
                if (!mounted) return;
                _toast('Test reminder in 1 minute. You can close the app now.');
              },
              icon: const Icon(Icons.timer),
              label: const Text('Test in 1 minute (close the app)'),
            ),
            const SizedBox(height: 28),
            Text('Phone-specific settings', style: text.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Some phones (Xiaomi / Redmi / POCO, Oppo, Realme, Vivo, OnePlus, '
              'Samsung, Huawei) stop apps in the background to save battery. '
              'If reminders do not arrive when the app is closed:\n\n'
              '•  Set Battery to "Unrestricted" / "No restrictions".\n'
              '•  Turn ON "Autostart" (Xiaomi, Oppo, Realme, Vivo).\n'
              '•  Lock the app in the recent-apps screen (padlock icon).\n'
              '•  Samsung: remove the app from "Sleeping apps".\n'
              '•  Do not "force stop" the app or swipe-clean with a cleaner app.',
              style: TextStyle(fontSize: 18, height: 1.4),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => _s.system.openAppDetailsSettings(),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Open app settings'),
            ),
            if (kDebugMode) ...[
              const SizedBox(height: 32),
              const Divider(),
              const Text('Developer (debug build only)',
                  style: TextStyle(fontSize: 18, color: AppColors.textMuted)),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _loadSamples,
                child: const Text('Add sample [TEST] medicines'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CheckTile extends StatelessWidget {
  const _CheckTile({
    required this.title,
    required this.ok,
    required this.fixLabel,
    required this.onFix,
  });

  final String title;
  final bool? ok;
  final String fixLabel;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final isOk = ok == true;
    final color = ok == null ? AppColors.upcoming : (isOk ? AppColors.taken : AppColors.missed);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: 2),
      ),
      child: Row(
        children: [
          Icon(
            ok == null ? Icons.help_outline : (isOk ? Icons.check_circle : Icons.cancel),
            color: color,
            size: 34,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: const TextStyle(fontSize: 19))),
          if (!isOk)
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(88, 52)),
              onPressed: onFix,
              child: Text(fixLabel),
            ),
        ],
      ),
    );
  }
}
