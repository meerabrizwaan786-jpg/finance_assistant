import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/formatters.dart';
import '../core/strings.dart';
import '../data/budget_repository.dart';
import '../models/budget.dart';

class BudgetProvider extends ChangeNotifier {
  final _repo = BudgetRepository();
  Map<String, int> _limits = {};

  Map<String, int> get limits => _limits;

  int? limitFor(String category) => _limits[category];

  Future<void> load() async {
    final list = await _repo.getAll();
    _limits = {for (final b in list) b.category: b.monthlyLimit};
    notifyListeners();
  }

  Future<void> setLimit(String category, int limit) async {
    await _repo.save(Budget(category: category, monthlyLimit: limit));
    await _resetAlerts(category);
    await load();
  }

  Future<void> remove(String category) async {
    await _repo.delete(category);
    await _resetAlerts(category);
    await load();
  }

  String _key(String category, int level) {
    final now = DateTime.now();
    return 'alert_${category}_${now.year}_${now.month}_$level';
  }

  Future<void> _resetAlerts(String category) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(category, 80));
    await prefs.remove(_key(category, 100));
  }

  /// Returns an alert once when a category crosses 80% or 100% this month.
  Future<({String text, bool over})?> checkAlert(String category, int spent) async {
    final limit = _limits[category];
    if (limit == null || limit <= 0) return null;
    final usage = spent / limit;
    final level = usage >= 1 ? 100 : (usage >= 0.8 ? 80 : 0);
    if (level == 0) return null;

    final prefs = await SharedPreferences.getInstance();
    final key = _key(category, level);
    if (prefs.getBool(key) ?? false) return null; // already shown this month
    await prefs.setBool(key, true);

    if (level == 100) {
      return (
        text: tr('Budget exceeded! {0}: {1} of {2}', [trCat(category), formatMoney(spent), formatMoney(limit)]),
        over: true,
      );
    }
    return (
      text: tr('Careful: {0} is at {1}% of its budget', [trCat(category), (usage * 100).round()]),
      over: false,
    );
  }
}
