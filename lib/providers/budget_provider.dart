import 'package:flutter/foundation.dart';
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
    await load();
  }

  Future<void> remove(String category) async {
    await _repo.delete(category);
    await load();
  }
}
