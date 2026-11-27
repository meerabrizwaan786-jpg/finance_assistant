import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/strings.dart';

class SettingsProvider extends ChangeNotifier {
  String? name;
  String? _pinHash;
  bool loaded = false;
  bool unlocked = false;
  ThemeMode themeMode = ThemeMode.system;
  bool biometric = false; // unlock with fingerprint
  String language = 'en'; // 'en' or 'ur'

  bool get isUrdu => language == 'ur';

  bool get pinEnabled => _pinHash != null;
  bool get isLocked => loaded && pinEnabled && !unlocked;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    name = prefs.getString('user_name');
    _pinHash = prefs.getString('pin_hash');
    themeMode = ThemeMode.values[prefs.getInt('theme_mode') ?? 0];
    language = prefs.getString('language') ?? 'en';
    biometric = prefs.getBool('biometric') ?? false;
    S.urdu = isUrdu;
    loaded = true;
    notifyListeners();
  }

  Future<void> setName(String value) async {
    name = value.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name!);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_mode', mode.index);
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    language = code;
    S.urdu = isUrdu;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', code);
    notifyListeners();
  }

  // The PIN is never stored directly, only its SHA-256 hash.
  String _hash(String pin) =>
      sha256.convert(utf8.encode('finance-assistant:$pin')).toString();

  bool checkPin(String pin) => _pinHash == _hash(pin);

  Future<void> setPin(String pin) async {
    _pinHash = _hash(pin);
    unlocked = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('pin_hash', _pinHash!);
    notifyListeners();
  }

  Future<void> removePin() async {
    _pinHash = null;
    biometric = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pin_hash');
    await prefs.remove('biometric');
    notifyListeners();
  }

  Future<void> setBiometric(bool value) async {
    biometric = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('biometric', value);
    notifyListeners();
  }

  /// Called after a successful fingerprint check.
  void unlockWithBiometric() {
    unlocked = true;
    notifyListeners();
  }

  bool unlock(String pin) {
    if (checkPin(pin)) {
      unlocked = true;
      notifyListeners();
      return true;
    }
    return false;
  }

  void lock() {
    if (pinEnabled) {
      unlocked = false;
      notifyListeners();
    }
  }
}
