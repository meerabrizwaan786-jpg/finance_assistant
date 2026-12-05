import 'strings.dart';

final _anyDigit = RegExp(r'\p{N}', unicode: true); // 0-9 and Urdu/Arabic digits
final _lettersAndSpaces = RegExp(r'^[\p{L}\p{M}]+( [\p{L}\p{M}]+)*$', unicode: true);
final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Names may contain letters (English or Urdu) and single spaces between words.
String? validateName(String? v) {
  final value = (v ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
  if (value.isEmpty) return tr('Please enter your name');
  if (_anyDigit.hasMatch(value)) return tr('Name cannot contain numbers');
  if (!_lettersAndSpaces.hasMatch(value)) return tr('Name can only contain letters and spaces');
  if (value.length < 2) return tr('Name is too short');
  return null;
}

/// Cleans a valid name: trims and keeps single spaces.
String cleanName(String v) => v.trim().replaceAll(RegExp(r'\s+'), ' ');

String? validateEmail(String? v) {
  final value = (v ?? '').trim();
  if (value.isEmpty) return tr('Please enter your email');
  if (!_emailPattern.hasMatch(value)) return tr('Please enter a valid email');
  return null;
}

String? validatePassword(String? v) {
  if ((v ?? '').length < 6) return tr('Password must be at least 6 characters');
  return null;
}
