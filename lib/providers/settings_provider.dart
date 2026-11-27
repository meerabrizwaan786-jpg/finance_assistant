import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider extends ChangeNotifier {
  String? name;
  String? _pinHash;
  bool loaded = false;
  bool unlocked = false;

  bool get pinEnabled => _pinHash != null;
  bool get isLocked => loaded && pinEnabled && !unlocked;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    name = prefs.getString('user_name');
    _pinHash = prefs.getString('pin_hash');
    loaded = true;
    notifyListeners();
  }

  Future<void> setName(String value) async {
    name = value.trim();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_name', name!);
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
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pin_hash');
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
