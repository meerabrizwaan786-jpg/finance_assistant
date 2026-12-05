import 'package:flutter/foundation.dart';
import '../data/transaction_repository.dart';
import '../models/transaction.dart';

class TransactionProvider extends ChangeNotifier {
  final _repo = TransactionRepository();
  List<TransactionModel> _items = [];
  bool _loading = true;

  List<TransactionModel> get items => _items;
  bool get loading => _loading;

  Future<void> load() async {
    _items = await _repo.getAll();
    _loading = false;
    notifyListeners();
  }

  Future<void> add(TransactionModel t) async {
    await _repo.insert(t);
    await load();
  }

  Future<void> update(TransactionModel t) async {
    await _repo.update(t);
    await load();
  }

  /// Deletes one transaction from the database and refreshes every screen.
  Future<bool> delete(TransactionModel t) async {
    if (t.id == null) return false;
    final removed = await _repo.delete(t.id!);
    await load();
    return removed == 1;
  }

  /// Puts a deleted transaction back (used by Undo).
  Future<void> restore(TransactionModel t) async {
    await _repo.insert(t);
    await load();
  }

  /// Empties the in-memory list (used at log out). The database is not touched.
  void clear() {
    _items = [];
    _loading = true;
    notifyListeners();
  }

  Future<void> clearAll() async {
    await _repo.deleteAll();
    await load();
  }

  // ---------- Summaries ----------
  int get totalIncome =>
      _items.where((t) => t.isIncome).fold(0, (s, t) => s + t.amount);

  int get totalExpense =>
      _items.where((t) => !t.isIncome).fold(0, (s, t) => s + t.amount);

  int get balance => totalIncome - totalExpense;

  List<TransactionModel> get recent => _items.take(5).toList();

  List<TransactionModel> inMonth(DateTime month) => _items
      .where((t) => t.date.year == month.year && t.date.month == month.month)
      .toList();

  int monthIncome(DateTime month) => inMonth(month)
      .where((t) => t.isIncome)
      .fold(0, (s, t) => s + t.amount);

  int monthExpense(DateTime month) => inMonth(month)
      .where((t) => !t.isIncome)
      .fold(0, (s, t) => s + t.amount);

  /// Expense total per category for one month.
  Map<String, int> categoryTotals(DateTime month) {
    final result = <String, int>{};
    for (final t in inMonth(month).where((t) => !t.isIncome)) {
      result[t.category] = (result[t.category] ?? 0) + t.amount;
    }
    return result;
  }

  /// Expense total per day of the month (day number -> amount).
  Map<int, int> dailyTotals(DateTime month) {
    final result = <int, int>{};
    for (final t in inMonth(month).where((t) => !t.isIncome)) {
      result[t.date.day] = (result[t.date.day] ?? 0) + t.amount;
    }
    return result;
  }
}
