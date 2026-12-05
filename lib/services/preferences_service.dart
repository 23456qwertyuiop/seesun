import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PreferencesService {
  static const _keyThemeMode = 'seesun_theme_mode';
  static const _keyLastCity = 'seesun_last_city';
  static const _keyLastModel = 'seesun_last_model';
  static const _keyFavorites = 'seesun_favorite_cities';
  static const _keyReminder = 'seesun_reminder_enabled';

  static Future<ThemeMode> loadThemeMode() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = prefs.getString(_keyThemeMode);
      return switch (val) {
        'dark' => ThemeMode.dark,
        'light' => ThemeMode.light,
        _ => ThemeMode.system,
      };
    } catch (_) {
      return ThemeMode.system;
    }
  }

  static Future<void> saveThemeMode(ThemeMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = switch (mode) {
        ThemeMode.dark => 'dark',
        ThemeMode.light => 'light',
        ThemeMode.system => 'system',
      };
      await prefs.setString(_keyThemeMode, val);
    } catch (_) {}
  }

  static Future<String> loadLastCity() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyLastCity) ?? '上海';
    } catch (_) {
      return '上海';
    }
  }

  static Future<void> saveLastCity(String city) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyLastCity, city);
    } catch (_) {}
  }

  static Future<String> loadLastModel() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_keyLastModel) ?? 'EC';
    } catch (_) {
      return 'EC';
    }
  }

  static Future<void> saveLastModel(String model) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyLastModel, model);
    } catch (_) {}
  }

  static Future<List<String>> loadFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_keyFavorites) ?? ['上海', '杭州', '大理'];
    } catch (_) {
      return ['上海', '杭州', '大理'];
    }
  }

  static Future<void> saveFavorites(List<String> favorites) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_keyFavorites, favorites);
    } catch (_) {}
  }

  static Future<bool> loadReminderEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_keyReminder) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> saveReminderEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_keyReminder, enabled);
    } catch (_) {}
  }
}
