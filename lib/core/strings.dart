import 'urdu_strings.dart';

/// Simple translation helper. English text is the key; Urdu comes from urduStrings.
class S {
  static bool urdu = false;
}

/// tr('Spent {0} of {1}', [a, b]) -> translated text with values filled in.
String tr(String en, [List<Object?> args = const []]) {
  var s = S.urdu ? (urduStrings[en] ?? en) : en;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i]}');
  }
  return s;
}

/// Category names are saved in English in the database and translated only for display.
String trCat(String category) => tr(category);
