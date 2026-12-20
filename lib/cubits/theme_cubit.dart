import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../services/local_db.dart';
import '../services/settings_service.dart';

/// Mengelola tema terang / gelap aplikasi dan menyimpannya di SQLite + SharedPreferences.
class ThemeCubit extends Cubit<ThemeMode> {
  final LocalDb db;

  ThemeCubit(this.db, [super.initialMode = ThemeMode.light]);

  bool get isDark => state == ThemeMode.dark;

  /// Membaca tema tersimpan sebelum runApp().
  static Future<ThemeMode> loadSavedTheme(LocalDb db) async {
    final sqliteValue = await db.getSetting('theme_mode');
    if (sqliteValue != null) {
      return sqliteValue == 'dark' ? ThemeMode.dark : ThemeMode.light;
    }
    try {
      final legacyDark = await SettingsService.getDarkMode();
      return legacyDark ? ThemeMode.dark : ThemeMode.light;
    } catch (_) {
      return ThemeMode.light;
    }
  }

  /// Beralih antara Light Mode dan Dark Mode lalu menyimpannya secara persisten.
  Future<void> toggleTheme() => setDarkMode(!isDark);

  /// Menetapkan Light Mode atau Dark Mode secara eksplisit.
  Future<void> setDarkMode(bool dark) async {
    final newMode = dark ? ThemeMode.dark : ThemeMode.light;
    emit(newMode);
    await db.saveSetting('theme_mode', newMode.name);
    try {
      await SettingsService.setDarkMode(dark);
    } catch (_) {
      // Abaikan jika SharedPreferences belum tersedia di lingkungan test terisolasi.
    }
  }
}
