import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../logic/reminder_plan.dart';
import '../models/medicine.dart';
import 'reminder_scheduler.dart';

/// Registers medicine reminders with Android's AlarmManager through
/// flutter_local_notifications.
///
/// Reminders are delivered by the OS, so they fire with the app closed.
/// After a reboot or app update, the plugin's ScheduledNotificationBootReceiver
/// (declared in AndroidManifest.xml) re-registers them.
class NotificationService implements ReminderScheduler {
  NotificationService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  // Changing the channel id creates a new channel; Android never lets apps
  // change an existing channel's importance/sound.
  static const channelId = 'medicine_reminders_v1';
  static const channelName = 'Medicine reminders';
  static const channelDescription = 'Reminders to take your medicines on time';

  /// Reserved id for the test reminder (never cancelled by a sync).
  static const testNotificationId = 999999;

  /// Small status-bar icon: android/app/src/main/res/drawable/ic_stat_pill.xml
  static const smallIcon = 'ic_stat_pill';

  bool _initialized = false;
  Future<void> _queue = Future<void>.value();
  String? currentTimeZone;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<void> init() async {
    if (_initialized) return;
    tzdata.initializeTimeZones();
    await _configureLocalTimeZone();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings(smallIcon),
      ),
    );
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDescription,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
    );
    _initialized = true;
  }

  /// Points the timezone package at the device's current zone. Called before
  /// every sync, so after travelling / a time-zone change the reminders are
  /// rebuilt for the new local time as soon as the app is opened.
  Future<void> _configureLocalTimeZone() async {
    String? name;
    try {
      // flutter_timezone 3.x/4.x return a String; 5.x returns an object with
      // an `identifier`. Support both.
      final dynamic info = await FlutterTimezone.getLocalTimezone();
      name = info is String ? info : info.identifier as String;
    } catch (e) {
      debugPrint('Could not read device time zone: $e');
    }
    tz.Location? location;
    if (name != null) {
      try {
        location = tz.getLocation(name);
      } catch (_) {
        location = null;
      }
    }
    location ??= _guessLocationFromOffset();
    tz.setLocalLocation(location);
    currentTimeZone = location.name;
  }

  tz.Location _guessLocationFromOffset() {
    final offset = DateTime.now().timeZoneOffset;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (tz.TZDateTime.now(loc).timeZoneOffset == offset) return loc;
    }
    return tz.UTC;
  }

  // ---------------------------------------------------------------------------
  // Permissions

  /// Android 13+: notification permission dialog.
  /// Android 12+: exact alarm permission (only opens Settings if not granted;
  /// the manifest declares USE_EXACT_ALARM so it is normally granted already).
  Future<void> requestPermissions() async {
    await init();
    final android = _android;
    if (android == null) return;
    await android.requestNotificationsPermission();
    final canExact = await android.canScheduleExactNotifications() ?? false;
    if (!canExact) await android.requestExactAlarmsPermission();
  }

  Future<bool> notificationsEnabled() async {
    await init();
    return await _android?.areNotificationsEnabled() ?? false;
  }

  Future<bool> exactAlarmsAllowed() async {
    await init();
    return await _android?.canScheduleExactNotifications() ?? false;
  }

  Future<void> requestExactAlarms() async {
    await init();
    await _android?.requestExactAlarmsPermission();
  }

  // ---------------------------------------------------------------------------
  // Scheduling

  @override
  Future<void> syncReminders({
    required List<Medicine> medicines,
    required Set<String> takenSlotsToday,
    required DateTime now,
  }) {
    // Run syncs one after another so two quick changes can never interleave
    // and leave duplicates behind.
    final run = _queue.then(
      (_) => _doSync(medicines: medicines, takenSlotsToday: takenSlotsToday, now: now),
    );
    _queue = run.catchError((Object e) {
      debugPrint('Reminder sync error: $e');
    });
    return run;
  }

  Future<void> _doSync({
    required List<Medicine> medicines,
    required Set<String> takenSlotsToday,
    required DateTime now,
  }) async {
    await init();
    await _configureLocalTimeZone();

    // 1. Cancel everything we scheduled before (except a pending test).
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id != testNotificationId) await _plugin.cancel(p.id);
    }

    // 2. Schedule the fresh plan.
    final plan = buildReminderPlan(
      medicines: medicines,
      now: now,
      takenSlotsToday: takenSlotsToday,
    );
    final mode = await _scheduleMode();
    final tzNow = tz.TZDateTime.now(tz.local);
    var id = 1;
    for (final r in plan) {
      final when = tz.TZDateTime(
        tz.local,
        r.fireAt.year,
        r.fireAt.month,
        r.fireAt.day,
        r.fireAt.hour,
        r.fireAt.minute,
      );
      if (!when.isAfter(tzNow)) continue;
      await _plugin.zonedSchedule(
        id++,
        r.title,
        r.body,
        when,
        _details(r.body),
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: r.repeatsDaily ? DateTimeComponents.time : null,
        payload: 'medicine:${r.medicineId}',
      );
    }
    debugPrint('Scheduled ${id - 1} reminders (zone: $currentTimeZone, mode: $mode)');
  }

  Future<AndroidScheduleMode> _scheduleMode() async {
    final exact = await _android?.canScheduleExactNotifications() ?? false;
    // Exact + allowWhileIdle fires on time even in Doze. Without the exact
    // permission Android may delay reminders (usually by minutes).
    return exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  NotificationDetails _details(String body) => NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.max,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          visibility: NotificationVisibility.public,
          styleInformation: BigTextStyleInformation(body),
          ticker: 'Medicine reminder',
          autoCancel: true,
        ),
      );

  // ---------------------------------------------------------------------------
  // Tests from the Reminder settings screen

  Future<void> showTestNow() async {
    await init();
    const body = 'This is how your medicine reminders will look.';
    await _plugin.show(testNotificationId, 'Test reminder', body, _details(body));
  }

  /// Schedules a test reminder in one minute so the user can close the app
  /// and check that reminders arrive.
  Future<void> scheduleTestInOneMinute() async {
    await init();
    await _configureLocalTimeZone();
    const body = 'Test: reminders are working even when the app is closed.';
    await _plugin.zonedSchedule(
      testNotificationId,
      'Test reminder',
      body,
      tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1)),
      _details(body),
      androidScheduleMode: await _scheduleMode(),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<int> pendingCount() async {
    await init();
    final pending = await _plugin.pendingNotificationRequests();
    return pending.where((p) => p.id != testNotificationId).length;
  }
}
