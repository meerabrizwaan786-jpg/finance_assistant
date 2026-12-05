import '../core/formatters.dart';
import '../core/session.dart';
import '../models/transaction.dart';
import 'database_helper.dart';

/// All SQL for transactions. Every query is limited to the logged-in user.
class TransactionRepository {
  final _helper = DatabaseHelper.instance;

  Future<int> insert(TransactionModel t) async {
    final db = await _helper.database;
    final map = t.toMap();
    if (t.id == null) map.remove('id'); // keep id only when undoing a delete
    map['user_id'] = Session.userId;
    return db.insert('transactions', map);
  }

  Future<void> update(TransactionModel t) async {
    final db = await _helper.database;
    await db.update('transactions', t.toMap(),
        where: 'id = ? AND user_id = ?', whereArgs: [t.id, Session.userId]);
  }

  /// Deletes exactly one transaction. Returns how many rows were removed (1 or 0).
  Future<int> delete(int id) async {
    final db = await _helper.database;
    return db.delete('transactions',
        where: 'id = ? AND user_id = ?', whereArgs: [id, Session.userId]);
  }

  Future<void> deleteAll() async {
    final db = await _helper.database;
    await db.delete('transactions', where: 'user_id = ?', whereArgs: [Session.userId]);
  }

  Future<List<TransactionModel>> getAll() async {
    final db = await _helper.database;
    final rows = await db.query('transactions',
        where: 'user_id = ?', whereArgs: [Session.userId], orderBy: 'date DESC, id DESC');
    return rows.map(TransactionModel.fromMap).toList();
  }

  /// Spending per category between start (included) and end (excluded).
  Future<Map<String, int>> categoryTotals(DateTime start, DateTime end) async {
    final db = await _helper.database;
    final rows = await db.rawQuery(
      "SELECT category, SUM(amount) AS total FROM transactions "
      "WHERE user_id = ? AND type = 'expense' AND date >= ? AND date < ? GROUP BY category",
      [Session.userId, dbDate(start), dbDate(end)],
    );
    return {
      for (final r in rows) r['category'] as String: (r['total'] as num).toInt()
    };
  }
}
