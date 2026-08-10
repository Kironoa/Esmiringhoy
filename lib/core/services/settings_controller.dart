import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsController extends ChangeNotifier {
  static const _kTheme = 'theme_mode';
  static const _kNotifications = 'notifications_enabled';
  static const _kReminderHours = 'reminder_hours';
  static const _kCurrency = 'currency_symbol';
  static const _kProfile = 'profile_name';

  ThemeMode _themeMode = ThemeMode.light;
  bool _notificationsEnabled = true;
  int _reminderHours = 24;
  String _currencySymbol = '\u20b1';
  String _profileName = '';

  ThemeMode get themeMode => _themeMode;
  bool get notificationsEnabled => _notificationsEnabled;
  int get reminderHours => _reminderHours;
  String get currencySymbol => _currencySymbol;
  String get profileName => _profileName;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final mode = prefs.getString(_kTheme) ?? 'light';
    _themeMode = switch (mode) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    _notificationsEnabled = prefs.getBool(_kNotifications) ?? true;
    _reminderHours = prefs.getInt(_kReminderHours) ?? 24;
    _currencySymbol = prefs.getString(_kCurrency) ?? '\u20b1';
    _profileName = prefs.getString(_kProfile) ?? '';
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kTheme, mode.name);
  }

  Future<void> setNotificationsEnabled(bool enabled) async {
    _notificationsEnabled = enabled;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kNotifications, enabled);
  }

  Future<void> setReminderHours(int hours) async {
    _reminderHours = hours;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_kReminderHours, hours);
  }

  Future<void> setCurrencySymbol(String symbol) async {
    _currencySymbol = symbol;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kCurrency, symbol);
  }

  Future<void> setProfileName(String name) async {
    _profileName = name.trim();
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kProfile, _profileName);
  }
}
