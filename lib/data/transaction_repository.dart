import '../core/formatters.dart';
import '../models/transaction.dart';
import 'database_helper.dart';

class TransactionRepository {
  final _helper = DatabaseHelper.instance;

  Future<int> insert(TransactionModel t) async {
    final db = await _helper.database;
    final map = t.toMap();
    if (t.id == null) map.remove('id'); // keep id only when undoing a delete
    return db.insert('transactions', map);
  }

  Future<void> update(TransactionModel t) async {
    final db = await _helper.database;
    await db.update('transactions', t.toMap(),
        where: 'id = ?', whereArgs: [t.id]);
  }

  Future<void> delete(int id) async {
    final db = await _helper.database;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteAll() async {
    final db = await _helper.database;
    await db.delete('transactions');
  }

  Future<List<TransactionModel>> getAll() async {
    final db = await _helper.database;
    final rows = await db.query('transactions', orderBy: 'date DESC, id DESC');
    return rows.map(TransactionModel.fromMap).toList();
  }

  /// Spending per category between start (included) and end (excluded).
  Future<Map<String, int>> categoryTotals(DateTime start, DateTime end) async {
    final db = await _helper.database;
    final rows = await db.rawQuery(
      "SELECT category, SUM(amount) AS total FROM transactions "
      "WHERE type = 'expense' AND date >= ? AND date < ? GROUP BY category",
      [dbDate(start), dbDate(end)],
    );
    return {
      for (final r in rows) r['category'] as String: (r['total'] as num).toInt()
    };
  }
}
