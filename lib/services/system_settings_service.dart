import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Talks to MainActivity.kt for things flutter_local_notifications does not
/// cover: battery optimisation status and opening system settings pages.
class SystemSettingsService {
  static const _channel = MethodChannel('medicine_reminder/system');

  /// True if Android will not restrict the app in the background.
  /// Returns null if it cannot be determined.
  Future<bool?> isIgnoringBatteryOptimizations() async {
    try {
      return await _channel.invokeMethod<bool>('isIgnoringBatteryOptimizations');
    } catch (e) {
      debugPrint('isIgnoringBatteryOptimizations failed: $e');
      return null;
    }
  }

  /// Shows the "Allow app to run in background / don't optimise" dialog.
  Future<bool> openBatteryOptimizationSettings() => _invoke('openBatteryOptimizationSettings');

  /// Opens this app's "App info" page (for manufacturer autostart settings).
  Future<bool> openAppDetailsSettings() => _invoke('openAppDetailsSettings');

  /// Opens this app's notification settings page.
  Future<bool> openNotificationSettings() => _invoke('openNotificationSettings');

  Future<bool> _invoke(String method) async {
    try {
      return await _channel.invokeMethod<bool>(method) ?? false;
    } catch (e) {
      debugPrint('$method failed: $e');
      return false;
    }
  }
}
