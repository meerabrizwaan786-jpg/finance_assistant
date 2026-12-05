import 'package:sqflite/sqflite.dart';
import '../core/session.dart';
import '../models/budget.dart';
import 'database_helper.dart';

/// All SQL for budgets, limited to the logged-in user.
class BudgetRepository {
  final _helper = DatabaseHelper.instance;

  Future<List<Budget>> getAll() async {
    final db = await _helper.database;
    final rows = await db.query('budgets',
        where: 'user_id = ?', whereArgs: [Session.userId], orderBy: 'category');
    return rows.map(Budget.fromMap).toList();
  }

  Future<void> save(Budget b) async {
    final db = await _helper.database;
    final map = b.toMap()..['user_id'] = Session.userId;
    await db.insert('budgets', map, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(String category) async {
    final db = await _helper.database;
    await db.delete('budgets',
        where: 'category = ? AND user_id = ?', whereArgs: [category, Session.userId]);
  }
}
