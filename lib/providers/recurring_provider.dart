import 'package:flutter/foundation.dart';
import '../data/planning_repository.dart';
import '../data/transaction_repository.dart';
import '../models/recurring.dart';
import '../models/transaction.dart';

class RecurringProvider extends ChangeNotifier {
  final _repo = PlanningRepository();
  final _txRepo = TransactionRepository();
  List<RecurringRule> _rules = [];

  List<RecurringRule> get rules => _rules;

  void clear() {
    _rules = [];
    notifyListeners();
  }

  Future<void> load() async {
    _rules = await _repo.getRecurring();
    notifyListeners();
  }

  Future<void> add(RecurringRule r) async {
    await _repo.insertRecurring(r);
    await load();
  }

  Future<void> remove(RecurringRule r) async {
    await _repo.deleteRecurring(r.id!);
    await load();
  }

  /// Adds this month's transaction for every rule whose day has come
  /// and that was not added yet this month. Returns how many were added.
  Future<int> applyDue() async {
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final rules = await _repo.getRecurring();
    var added = 0;
    for (final r in rules) {
      if (r.lastAdded == monthKey) continue; // already added this month
      if (now.day < r.dayOfMonth) continue; // its day has not come yet
      await _txRepo.insert(TransactionModel(
        type: r.type,
        amount: r.amount,
        category: r.category,
        date: DateTime(now.year, now.month, r.dayOfMonth),
        note: (r.note ?? '').isEmpty ? 'Recurring ${r.category}' : r.note,
      ));
      await _repo.setLastAdded(r.id!, monthKey);
      added++;
    }
    if (added > 0) await load();
    return added;
  }
}
