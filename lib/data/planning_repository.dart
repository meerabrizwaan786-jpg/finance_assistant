import '../models/goal.dart';
import '../models/recurring.dart';
import 'database_helper.dart';

/// SQL for recurring transactions and savings goals.
class PlanningRepository {
  final _helper = DatabaseHelper.instance;

  // ---------- Recurring ----------
  Future<List<RecurringRule>> getRecurring() async {
    final db = await _helper.database;
    final rows = await db.query('recurring', orderBy: 'day_of_month, id');
    return rows.map(RecurringRule.fromMap).toList();
  }

  Future<void> insertRecurring(RecurringRule r) async {
    final db = await _helper.database;
    final map = r.toMap()..remove('id');
    await db.insert('recurring', map);
  }

  Future<void> deleteRecurring(int id) async {
    final db = await _helper.database;
    await db.delete('recurring', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setLastAdded(int id, String month) async {
    final db = await _helper.database;
    await db.update('recurring', {'last_added': month}, where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Goals ----------
  Future<List<Goal>> getGoals() async {
    final db = await _helper.database;
    final rows = await db.query('goals', orderBy: 'id');
    return rows.map(Goal.fromMap).toList();
  }

  Future<void> insertGoal(Goal g) async {
    final db = await _helper.database;
    final map = g.toMap()..remove('id');
    await db.insert('goals', map);
  }

  Future<void> updateSaved(int id, int saved) async {
    final db = await _helper.database;
    await db.update('goals', {'saved': saved}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> deleteGoal(int id) async {
    final db = await _helper.database;
    await db.delete('goals', where: 'id = ?', whereArgs: [id]);
  }
}
