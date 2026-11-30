import 'package:shared_preferences/shared_preferences.dart';

/// Small app settings kept in SharedPreferences.
class SettingsStore {
  SettingsStore(this._prefs);

  final SharedPreferences _prefs;

  static const _lastGeneratedDate = 'last_generated_date';
  static const _permissionsAsked = 'permissions_asked';

  /// Last day (yyyy-MM-dd) for which dose records were generated.
  String? get lastGeneratedDate => _prefs.getString(_lastGeneratedDate);
  Future<void> setLastGeneratedDate(String key) =>
      _prefs.setString(_lastGeneratedDate, key);

  /// Whether the first-launch permission explanation was already shown.
  bool get permissionsAsked => _prefs.getBool(_permissionsAsked) ?? false;
  Future<void> setPermissionsAsked() => _prefs.setBool(_permissionsAsked, true);
}
