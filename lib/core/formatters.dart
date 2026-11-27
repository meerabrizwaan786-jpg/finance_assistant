import 'package:intl/intl.dart';

final _money = NumberFormat.decimalPattern('en_US');

/// 12500 -> "Rs. 12,500"
String formatMoney(int amount) => 'Rs. ${_money.format(amount)}';

/// For showing on screen: "5 Nov 2026"
String formatDate(DateTime d) => DateFormat('d MMM yyyy').format(d);

/// For saving in the database: "2026-11-05"
String dbDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// "November 2026"
String monthLabel(DateTime d) => DateFormat('MMMM yyyy').format(d);
