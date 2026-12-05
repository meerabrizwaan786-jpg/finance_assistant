import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/session.dart';
import '../core/strings.dart';
import '../data/user_repository.dart';

/// Recovery questions offered at sign up (English is the key; shown with tr()).
const recoveryQuestions = [
  'What is your favourite food?',
  'In which city were you born?',
  'What is the name of your best friend?',
  'What was the name of your first school?',
];

class SettingsProvider extends ChangeNotifier {
  final _users = UserRepository();

  // ----- Device settings -----
  bool loaded = false;
  ThemeMode themeMode = ThemeMode.system;
  String language = 'en'; // 'en' or 'ur'
  bool get isUrdu => language == 'ur';

  // ----- Accounts -----
  bool hasAccount = false; // at least one account exists on this phone
  bool loggedIn = false;
  int? userId;
  String? name;
  String? email;
  String? lastEmail; // pre-fills the login form
  String? legacyName; // name typed before accounts existed (pre-fills sign up)
  bool needsRecovery = false; // logged-in account has no recovery question yet

  // ----- App lock for the logged-in user -----
  String? _pinHash;
  bool biometric = false;
  bool unlocked = false;
  bool get pinEnabled => _pinHash != null;
  bool get isLocked => loaded && loggedIn && pinEnabled && !unlocked;

  // ---------- Hashing ----------
  // Passwords and answers are never stored: only SHA-256 hashes with a random salt.
  static String _hashPassword(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  static String _normaliseAnswer(String a) => a.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

  static String _hashAnswer(String answer, String salt) =>
      sha256.convert(utf8.encode('$salt:answer:${_normaliseAnswer(answer)}')).toString();

  static String _newSalt() {
    final rnd = Random.secure();
    return base64UrlEncode(List<int>.generate(16, (_) => rnd.nextInt(256)));
  }

  String _pinKey(int id) => 'pin_hash_$id';
  String _bioKey(int id) => 'biometric_$id';

  // ---------- Loading ----------
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    themeMode = ThemeMode.values[prefs.getInt('theme_mode') ?? 0];
    language = prefs.getString('language') ?? 'en';
    S.urdu = isUrdu;

    await _migrateOldAccount(prefs);

    hasAccount = await _users.count() > 0;
    lastEmail = prefs.getString('last_email');
    legacyName = prefs.getString('user_name');

    final savedId = prefs.getInt('current_user_id');
    if (savedId != null) {
      final user = await _users.findById(savedId);
      if (user != null) {
        await _startSession(user, prefs);
        unlocked = false; // ask for the PIN when the app opens
      } else {
        await prefs.remove('current_user_id');
      }
    }
    loaded = true;
    notifyListeners();
  }

  /// Version 6 kept one account in SharedPreferences. Move it into the users
  /// table and give it all existing data. Nothing is deleted.
  Future<void> _migrateOldAccount(SharedPreferences prefs) async {
    final oldEmail = prefs.getString('account_email');
    final oldHash = prefs.getString('account_hash');
    final oldSalt = prefs.getString('account_salt');
    if (oldEmail == null || oldHash == null || oldSalt == null) return;

    var user = await _users.findByEmail(oldEmail);
    if (user == null) {
      final id = await _users.create(
        name: prefs.getString('user_name') ?? '',
        email: oldEmail,
        passwordHash: oldHash, // same hash format, so the old password still works
        salt: oldSalt,
      );
      await _users.claimUnownedData(id);
      final oldPin = prefs.getString('pin_hash');
      if (oldPin != null) await prefs.setString(_pinKey(id), oldPin);
      if (prefs.getBool('biometric') ?? false) await prefs.setBool(_bioKey(id), true);
      if (prefs.getBool('logged_in') ?? false) await prefs.setInt('current_user_id', id);
      await prefs.setString('last_email', oldEmail);
    }
    for (final k in ['account_email', 'account_hash', 'account_salt', 'logged_in', 'pin_hash', 'biometric']) {
      await prefs.remove(k);
    }
  }

  Future<void> _startSession(UserAccount user, SharedPreferences prefs) async {
    Session.userId = user.id;
    userId = user.id;
    name = user.name;
    email = user.email;
    loggedIn = true;
    needsRecovery = !user.hasRecovery;
    _pinHash = prefs.getString(_pinKey(user.id));
    biometric = prefs.getBool(_bioKey(user.id)) ?? false;
    await prefs.setInt('current_user_id', user.id);
    await prefs.setString('last_email', user.email);
    lastEmail = user.email;
  }

  // ---------- Sign up / log in / log out ----------
  /// Returns null on success, or an error message key.
  Future<String?> signUp({
    required String newName,
    required String newEmail,
    required String password,
    required String question,
    required String answer,
  }) async {
    if (await _users.findByEmail(newEmail) != null) {
      return 'An account with this email already exists. Please log in.';
    }
    final isFirstAccount = await _users.count() == 0;
    final salt = _newSalt();
    final id = await _users.create(
      name: newName,
      email: newEmail,
      passwordHash: _hashPassword(password, salt),
      salt: salt,
      question: question,
      answerHash: _hashAnswer(answer, salt),
    );
    // The first account on this phone keeps any data entered before accounts existed
    if (isFirstAccount) await _users.claimUnownedData(id);

    final prefs = await SharedPreferences.getInstance();
    await _startSession((await _users.findById(id))!, prefs);
    hasAccount = true;
    unlocked = true;
    notifyListeners();
    return null;
  }

  Future<bool> login(String loginEmail, String password) async {
    final user = await _users.findByEmail(loginEmail);
    if (user == null || user.passwordHash != _hashPassword(password, user.salt)) return false;
    final prefs = await SharedPreferences.getInstance();
    await _startSession(user, prefs);
    unlocked = true; // the password is stronger than the PIN
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('current_user_id');
    Session.userId = 0;
    loggedIn = false;
    userId = null;
    name = null;
    email = null;
    _pinHash = null;
    biometric = false;
    unlocked = false;
    notifyListeners();
  }

  Future<bool> changePassword(String current, String newPassword) async {
    final user = userId == null ? null : await _users.findById(userId!);
    if (user == null || user.passwordHash != _hashPassword(current, user.salt)) return false;
    await _users.updatePassword(user.id, _hashPassword(newPassword, user.salt));
    return true;
  }

  // ---------- Forgot password (no data is touched) ----------
  /// The recovery question of an account, or null if the email is unknown.
  /// Returns '' when the account exists but has no question yet.
  Future<String?> recoveryQuestionFor(String loginEmail) async {
    final user = await _users.findByEmail(loginEmail);
    if (user == null) return null;
    return user.question ?? '';
  }

  /// Checks the answer and sets a new password. Only the password changes:
  /// the account id and all its data stay exactly the same.
  Future<bool> resetPassword(String loginEmail, String answer, String newPassword) async {
    final user = await _users.findByEmail(loginEmail);
    if (user == null || !user.hasRecovery) return false;
    if (user.answerHash != _hashAnswer(answer, user.salt)) return false;
    await _users.updatePassword(user.id, _hashPassword(newPassword, user.salt));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('last_email', user.email);
    lastEmail = user.email;
    notifyListeners();
    return true;
  }

  Future<void> setRecovery(String question, String answer) async {
    final user = userId == null ? null : await _users.findById(userId!);
    if (user == null) return;
    await _users.setRecovery(user.id, question, _hashAnswer(answer, user.salt));
    needsRecovery = false;
    notifyListeners();
  }

  Future<void> setName(String value) async {
    if (userId == null) return;
    name = value.trim();
    await _users.updateName(userId!, name!);
    notifyListeners();
  }

  // ---------- Theme and language ----------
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

  // ---------- PIN and fingerprint (per user) ----------
  // The PIN is never stored directly, only its SHA-256 hash.
  String _hash(String pin) =>
      sha256.convert(utf8.encode('finance-assistant:$pin')).toString();

  bool checkPin(String pin) => _pinHash == _hash(pin);

  Future<void> setPin(String pin) async {
    if (userId == null) return;
    _pinHash = _hash(pin);
    unlocked = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinKey(userId!), _pinHash!);
    notifyListeners();
  }

  Future<void> removePin() async {
    if (userId == null) return;
    _pinHash = null;
    biometric = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pinKey(userId!));
    await prefs.remove(_bioKey(userId!));
    notifyListeners();
  }

  Future<void> setBiometric(bool value) async {
    if (userId == null) return;
    biometric = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bioKey(userId!), value);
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
