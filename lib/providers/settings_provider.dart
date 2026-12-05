import 'dart:convert';
import 'dart:math';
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
  // Local account (stored only on this phone)
  String? email;
  String? _pwHash;
  String? _pwSalt;
  bool loggedIn = false;

  bool get hasAccount => email != null && _pwHash != null;
  bool get isLocked => loaded && loggedIn && pinEnabled && !unlocked;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    name = prefs.getString('user_name');
    _pinHash = prefs.getString('pin_hash');
    themeMode = ThemeMode.values[prefs.getInt('theme_mode') ?? 0];
    language = prefs.getString('language') ?? 'en';
    biometric = prefs.getBool('biometric') ?? false;
    email = prefs.getString('account_email');
    _pwHash = prefs.getString('account_hash');
    _pwSalt = prefs.getString('account_salt');
    loggedIn = prefs.getBool('logged_in') ?? false;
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

  // ---------- Account ----------
  // Passwords are never stored: only a SHA-256 hash with a random salt.
  String _hashPassword(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  Future<void> signUp(String newName, String newEmail, String password) async {
    final rnd = Random.secure();
    final salt = base64UrlEncode(List<int>.generate(16, (_) => rnd.nextInt(256)));
    name = newName.trim();
    email = newEmail.trim().toLowerCase();
    _pwSalt = salt;
    _pwHash = _hashPassword(password, salt);
    loggedIn = true;
    unlocked = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name!);
    await prefs.setString('account_email', email!);
    await prefs.setString('account_salt', salt);
    await prefs.setString('account_hash', _pwHash!);
    await prefs.setBool('logged_in', true);
    notifyListeners();
  }

  bool _passwordMatches(String password) =>
      _pwSalt != null && _pwHash == _hashPassword(password, _pwSalt!);

  Future<bool> login(String loginEmail, String password) async {
    if (loginEmail.trim().toLowerCase() != email || !_passwordMatches(password)) return false;
    loggedIn = true;
    unlocked = true; // the password is stronger than the PIN
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('logged_in', true);
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    loggedIn = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('logged_in', false);
    notifyListeners();
  }

  Future<bool> changePassword(String current, String newPassword) async {
    if (!_passwordMatches(current)) return false;
    _pwHash = _hashPassword(newPassword, _pwSalt!);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('account_hash', _pwHash!);
    return true;
  }

  /// Deletes the account and all settings (used by "Forgot password").
  Future<void> resetEverything() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    name = null;
    email = null;
    _pwHash = null;
    _pwSalt = null;
    _pinHash = null;
    loggedIn = false;
    unlocked = false;
    biometric = false;
    themeMode = ThemeMode.system;
    language = 'en';
    S.urdu = false;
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
