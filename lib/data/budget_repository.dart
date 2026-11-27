import 'package:sqflite/sqflite.dart';
import '../models/budget.dart';
import 'database_helper.dart';

class BudgetRepository {
  final _helper = DatabaseHelper.instance;

  Future<List<Budget>> getAll() async {
    final db = await _helper.database;
    final rows = await db.query('budgets', orderBy: 'category');
    return rows.map(Budget.fromMap).toList();
  }

  Future<void> save(Budget b) async {
    final db = await _helper.database;
    await db.insert('budgets', b.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(String category) async {
    final db = await _helper.database;
    await db.delete('budgets', where: 'category = ?', whereArgs: [category]);
  }
}
