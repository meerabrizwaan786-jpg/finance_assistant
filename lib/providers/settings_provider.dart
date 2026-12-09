import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/session.dart';
import '../core/strings.dart';
import '../data/firestore_db.dart';

/// Recovery questions from an older version (kept so old screens still compile;
/// password recovery is now done with Firebase's reset email).
const recoveryQuestions = [
  'What is your favourite food?',
  'In which city were you born?',
  'What is the name of your best friend?',
  'What was the name of your first school?',
];

/// Device settings (theme, language, PIN) and the logged-in account.
/// Accounts use Firebase Authentication; all money data is in Cloud Firestore.
class SettingsProvider extends ChangeNotifier {
  /// Set in main() when Firebase starts correctly.
  static bool firebaseReady = false;

  // ----- Device settings -----
  bool loaded = false;
  ThemeMode themeMode = ThemeMode.system;
  String language = 'en'; // 'en' or 'ur'
  bool get isUrdu => language == 'ur';

  // ----- Account -----
  bool hasAccount = false; // someone has logged in on this phone before
  bool loggedIn = false;
  String? userId; // Firebase uid
  String? name;
  String? email;
  String? lastEmail; // pre-fills the login form
  String? legacyName; // name typed in an older version (pre-fills sign up)
  bool needsRecovery = false; // not used any more (reset is by email)

  // ----- App lock for the logged-in user -----
  String? _pinHash;
  bool biometric = false;
  bool unlocked = false;
  bool get pinEnabled => _pinHash != null;
  bool get isLocked => loaded && loggedIn && pinEnabled && !unlocked;

  String _pinKey(String id) => 'pin_hash_$id';
  String _bioKey(String id) => 'biometric_$id';

  // ---------- Loading ----------
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    themeMode = ThemeMode.values[prefs.getInt('theme_mode') ?? 0];
    language = prefs.getString('language') ?? 'en';
    S.urdu = isUrdu;
    lastEmail = prefs.getString('last_email');
    legacyName = prefs.getString('user_name');

    // Firebase remembers the login, so the user stays logged in (also offline)
    final user = firebaseReady ? FirebaseAuth.instance.currentUser : null;
    if (user != null) {
      await _startSession(user, prefs);
      unlocked = false; // ask for the PIN when the app opens
    }
    hasAccount = lastEmail != null || user != null;
    loaded = true;
    notifyListeners();
  }

  Future<void> _startSession(User user, SharedPreferences prefs) async {
    Session.uid = user.uid;
    userId = user.uid;
    email = (user.email ?? '').toLowerCase();
    name = (user.displayName == null || user.displayName!.trim().isEmpty)
        ? email!.split('@').first
        : user.displayName;
    loggedIn = true;
    needsRecovery = false;
    _pinHash = prefs.getString(_pinKey(user.uid));
    biometric = prefs.getBool(_bioKey(user.uid)) ?? false;
    await prefs.setString('last_email', email!);
    lastEmail = email;
  }

  /// Saves name and email in users/{uid} (the profile document).
  Future<void> _saveProfile() async {
    if (userId == null) return;
    await FirestoreDb.write(FirestoreDb.userDoc.set({
      'name': name,
      'email': email,
      'updated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)));
  }

  Future<void> _finishLogin(User user) async {
    final prefs = await SharedPreferences.getInstance();
    await _startSession(user, prefs);
    hasAccount = true;
    unlocked = true; // the password is stronger than the PIN
    notifyListeners();
  }

  // ---------- Sign up / log in / log out (Firebase Authentication) ----------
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

  /// Returns null on success, or an error message key.
  Future<String?> signUp({
    required String newName,
    required String newEmail,
    required String password,
  }) async {
    if (!firebaseReady) return 'Online login is not available. Check your internet connection and try again.';
    try {
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: newEmail.trim().toLowerCase(), password: password);
      final user = cred.user!;
      await user.updateDisplayName(newName);
      await user.reload();
      try {
        await user.sendEmailVerification();
      } catch (_) {}
      await _finishLogin(FirebaseAuth.instance.currentUser ?? user);
      name = newName;
      await _saveProfile();
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e);
    }
  }

  /// Returns null on success, or an error message key.
  Future<String?> login(String loginEmail, String password) async {
    if (!firebaseReady) return 'Online login is not available. Check your internet connection and try again.';
    try {
      final cred = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: loginEmail.trim().toLowerCase(), password: password);
      await _finishLogin(cred.user!);
      await _saveProfile();
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e);
    }
  }

  Future<void> logout() async {
    if (firebaseReady) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    Session.uid = '';
    loggedIn = false;
    userId = null;
    name = null;
    email = null;
    _pinHash = null;
    biometric = false;
    unlocked = false;
    notifyListeners();
  }

  /// Changes the password in Firebase. Null means success.
  Future<String?> changePassword(String current, String newPassword) async {
    if (!firebaseReady || email == null) {
      return 'No internet connection. Connect to the internet and try again.';
    }
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return 'Please log out and log in again, then try once more.';
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: email!, password: current));
      await user.updatePassword(newPassword);
      return null;
    } on FirebaseAuthException catch (e) {
      if (_wrongCredentialCodes.contains(e.code)) return 'Current password is wrong';
      return _authError(e);
    }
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

  Future<void> setName(String value) async {
    if (userId == null) return;
    name = value.trim();
    notifyListeners();
    try {
      await FirebaseAuth.instance.currentUser?.updateDisplayName(name);
    } catch (_) {}
    await _saveProfile();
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
