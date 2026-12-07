import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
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
  /// Set in main() when Firebase starts correctly.
  static bool firebaseReady = false;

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
    needsRecovery = false;
    _pinHash = prefs.getString(_pinKey(user.id));
    biometric = prefs.getBool(_bioKey(user.id)) ?? false;
    await prefs.setInt('current_user_id', user.id);
    await prefs.setString('last_email', user.email);
    lastEmail = user.email;
  }

  // ---------- Sign up / log in / log out (Firebase Authentication) ----------
  // Firebase checks the email and password online. A local profile in the
  // users table keeps this person's data on this phone and allows offline login.

  static const _wrongCredentialCodes = {
    'user-not-found',
    'wrong-password',
    'invalid-credential',
    'invalid-login-credentials',
    'INVALID_LOGIN_CREDENTIALS',
  };

  /// Turns a Firebase error into a message key for tr().
  static String _authError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'An account with this email already exists. Please log in.';
      case 'invalid-email':
        return 'Please enter a valid email';
      case 'weak-password':
        return 'Password must be at least 6 characters';
      case 'network-request-failed':
        return 'No internet connection. Connect to the internet and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a few minutes and try again.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'operation-not-allowed':
        return 'Email login is not turned on in Firebase. Enable Email/Password in the Firebase console.';
      case 'requires-recent-login':
        return 'Please log out and log in again, then try once more.';
    }
    if (_wrongCredentialCodes.contains(e.code)) return 'Wrong email or password';
    return 'Login failed. Please try again.';
  }

  bool _matches(UserAccount u, String password) => u.passwordHash == _hashPassword(password, u.salt);

  /// Makes sure this phone has a local profile for the account and that its
  /// saved password matches, so offline login keeps working.
  Future<UserAccount> _ensureLocal(String emailLc, String? displayName, String password) async {
    var local = await _users.findByEmail(emailLc);
    if (local == null) {
      final isFirstAccount = await _users.count() == 0;
      final salt = _newSalt();
      final id = await _users.create(
        name: (displayName == null || displayName.trim().isEmpty) ? emailLc.split('@').first : displayName,
        email: emailLc,
        passwordHash: _hashPassword(password, salt),
        salt: salt,
      );
      // The first account on this phone keeps data entered before accounts existed
      if (isFirstAccount) await _users.claimUnownedData(id);
    } else if (!_matches(local, password)) {
      await _users.updatePassword(local.id, _hashPassword(password, local.salt));
    }
    return (await _users.findByEmail(emailLc))!;
  }

  Future<void> _finishLogin(UserAccount local) async {
    final prefs = await SharedPreferences.getInstance();
    await _startSession(local, prefs);
    hasAccount = true;
    unlocked = true; // the password is stronger than the PIN
    needsRecovery = false; // password reset is done by email now
    notifyListeners();
  }

  /// Returns null on success, or an error message key.
  Future<String?> signUp({
    required String newName,
    required String newEmail,
    required String password,
  }) async {
    final emailLc = newEmail.trim().toLowerCase();
    if (!firebaseReady) return 'Online login is not available. Check your internet connection and try again.';
    try {
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: emailLc, password: password);
      await cred.user?.updateDisplayName(newName);
      try {
        await cred.user?.sendEmailVerification();
      } catch (_) {}
    } on FirebaseAuthException catch (e) {
      return _authError(e);
    }
    final local = await _ensureLocal(emailLc, newName, password);
    if (local.name != newName) await _users.updateName(local.id, newName);
    await _finishLogin((await _users.findById(local.id))!);
    return null;
  }

  /// Returns null on success, or an error message key.
  Future<String?> login(String loginEmail, String password) async {
    final emailLc = loginEmail.trim().toLowerCase();
    var online = firebaseReady;
    if (online) {
      try {
        final cred = await FirebaseAuth.instance
            .signInWithEmailAndPassword(email: emailLc, password: password);
        await _finishLogin(await _ensureLocal(emailLc, cred.user?.displayName, password));
        return null;
      } on FirebaseAuthException catch (e) {
        if (e.code == 'network-request-failed') {
          online = false; // no internet: check the password saved on this phone below
        } else if (_wrongCredentialCodes.contains(e.code)) {
          // An account made before Firebase was added: create it online with the same password
          final local = await _users.findByEmail(emailLc);
          if (local == null || !_matches(local, password)) return 'Wrong email or password';
          try {
            final cred = await FirebaseAuth.instance
                .createUserWithEmailAndPassword(email: emailLc, password: password);
            await cred.user?.updateDisplayName(local.name);
            await _finishLogin(local);
            return null;
          } on FirebaseAuthException catch (e2) {
            if (e2.code == 'email-already-in-use') return 'Wrong email or password';
            return _authError(e2);
          }
        } else {
          return _authError(e);
        }
      }
    }
    // Offline: use the password saved on this phone (from the last online login)
    final local = await _users.findByEmail(emailLc);
    if (local != null && _matches(local, password)) {
      await _finishLogin(local);
      return null;
    }
    return 'Wrong email or password';
  }

  Future<void> logout() async {
    if (firebaseReady) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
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

  /// Changes the password online (Firebase) and on this phone. Null means success.
  Future<String?> changePassword(String current, String newPassword) async {
    if (!firebaseReady || email == null || userId == null) {
      return 'No internet connection. Connect to the internet and try again.';
    }
    try {
      final auth = FirebaseAuth.instance;
      var user = auth.currentUser;
      if (user == null || user.email?.toLowerCase() != email) {
        await auth.signInWithEmailAndPassword(email: email!, password: current);
        user = auth.currentUser;
      } else {
        await user.reauthenticateWithCredential(
            EmailAuthProvider.credential(email: email!, password: current));
      }
      await user!.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      if (_wrongCredentialCodes.contains(e.code)) return 'Current password is wrong';
      return _authError(e);
    }
    final local = await _users.findById(userId!);
    if (local != null) await _users.updatePassword(local.id, _hashPassword(newPassword, local.salt));
    return null;
  }

  /// Sends Firebase's password reset email. The account and its data are not changed.
  Future<String?> sendPasswordReset(String loginEmail) async {
    if (!firebaseReady) return 'Online login is not available. Check your internet connection and try again.';
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: loginEmail.trim().toLowerCase());
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') return 'No account with this email.';
      return _authError(e);
    }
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
