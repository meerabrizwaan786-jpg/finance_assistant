import 'package:intl/intl.dart';
import 'strings.dart';

final _money = NumberFormat.decimalPattern('en_US');

String _locale(bool english) => (S.urdu && !english) ? 'ur' : 'en_US';

/// 12500 -> "Rs. 12,500"
String formatMoney(int amount) => 'Rs. ${_money.format(amount)}';

/// For showing on screen: "5 Nov 2026" (Urdu month names when Urdu is on)
String formatDate(DateTime d, {bool english = false}) =>
    DateFormat('d MMM yyyy', _locale(english)).format(d);

/// For saving in the database: "2026-11-05" (always English digits and format)
String dbDate(DateTime d) => DateFormat('yyyy-MM-dd', 'en_US').format(d);

/// "November 2026"
String monthLabel(DateTime d, {bool english = false}) =>
    DateFormat('MMMM yyyy', _locale(english)).format(d);

/// "Nov" (Urdu month name when Urdu is on)
String shortMonth(DateTime d, {bool english = false}) =>
    DateFormat(S.urdu && !english ? 'MMMM' : 'MMM', _locale(english)).format(d);
