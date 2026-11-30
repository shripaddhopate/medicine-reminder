import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/app_database.dart';
import 'data/dose_repository.dart';
import 'data/medicine_repository.dart';
import 'services/medicine_service.dart';
import 'services/notification_service.dart';
import 'services/settings_store.dart';
import 'services/system_settings_service.dart';

/// Holds the app's single instances. Created once in main().
class AppServices {
  AppServices({
    required this.medicines,
    required this.notifications,
    required this.settings,
    required this.system,
  });

  final MedicineService medicines;
  final NotificationService notifications;
  final SettingsStore settings;
  final SystemSettingsService system;

  static Future<AppServices> create() async {
    final database = await AppDatabase.open();
    final prefs = await SharedPreferences.getInstance();
    final settings = SettingsStore(prefs);
    final notifications = NotificationService();
    try {
      await notifications.init();
    } catch (e) {
      debugPrint('Notification init failed: $e');
    }
    final service = MedicineService(
      medicines: MedicineRepository(database.db),
      doses: DoseRepository(database.db),
      settings: settings,
      reminders: notifications,
    );
    return AppServices(
      medicines: service,
      notifications: notifications,
      settings: settings,
      system: SystemSettingsService(),
    );
  }
}
