import 'package:shared_preferences/shared_preferences.dart';
import 'local_db.dart';

/// Service untuk mengelola pengaturan aplikasi (sinkronisasi SharedPreferences & SQLite).
class SettingsService {
  static const String _darkModeKey = 'dark_mode';
  static const String _autoLoginKey = 'auto_login';

  /// Get dark mode setting
  static Future<bool> getDarkMode() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_darkModeKey)) {
      return prefs.getBool(_darkModeKey) ?? false;
    }
    final sqliteValue = await LocalDb.instance.getSetting('theme_mode');
    return sqliteValue == 'dark';
  }

  /// Set dark mode setting
  static Future<void> setDarkMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_darkModeKey, value);
    await LocalDb.instance.saveSetting('theme_mode', value ? 'dark' : 'light');
  }

  /// Get auto login setting
  static Future<bool> getAutoLogin() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.containsKey(_autoLoginKey)) {
      return prefs.getBool(_autoLoginKey) ?? true;
    }
    final sqliteValue = await LocalDb.instance.getSetting(_autoLoginKey);
    if (sqliteValue != null) {
      return sqliteValue == 'true';
    }
    return true;
  }

  /// Set auto login setting
  static Future<void> setAutoLogin(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoLoginKey, value);
    await LocalDb.instance.saveSetting(_autoLoginKey, value ? 'true' : 'false');
  }

  /// Enable auto login (called after successful login)
  static Future<void> enableAutoLoginOnLogin() async {
    await setAutoLogin(true);
  }
}
