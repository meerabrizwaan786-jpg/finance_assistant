import '../core/session.dart';
import '../models/goal.dart';
import '../models/recurring.dart';
import 'database_helper.dart';

/// SQL for recurring transactions and savings goals.
class PlanningRepository {
  final _helper = DatabaseHelper.instance;

  // ---------- Recurring ----------
  Future<List<RecurringRule>> getRecurring() async {
    final db = await _helper.database;
    final rows = await db.query('recurring',
        where: 'user_id = ?', whereArgs: [Session.userId], orderBy: 'day_of_month, id');
    return rows.map(RecurringRule.fromMap).toList();
  }

  Future<void> insertRecurring(RecurringRule r) async {
    final db = await _helper.database;
    final map = r.toMap()..remove('id');
    map['user_id'] = Session.userId;
    await db.insert('recurring', map);
  }

  Future<void> deleteRecurring(int id) async {
    final db = await _helper.database;
    await db.delete('recurring', where: 'id = ? AND user_id = ?', whereArgs: [id, Session.userId]);
  }

  Future<void> setLastAdded(int id, String month) async {
    final db = await _helper.database;
    await db.update('recurring', {'last_added': month},
        where: 'id = ? AND user_id = ?', whereArgs: [id, Session.userId]);
  }

  // ---------- Goals ----------
  Future<List<Goal>> getGoals() async {
    final db = await _helper.database;
    final rows = await db.query('goals',
        where: 'user_id = ?', whereArgs: [Session.userId], orderBy: 'id');
    return rows.map(Goal.fromMap).toList();
  }

  Future<void> insertGoal(Goal g) async {
    final db = await _helper.database;
    final map = g.toMap()..remove('id');
    map['user_id'] = Session.userId;
    await db.insert('goals', map);
  }

  Future<void> updateSaved(int id, int saved) async {
    final db = await _helper.database;
    await db.update('goals', {'saved': saved},
        where: 'id = ? AND user_id = ?', whereArgs: [id, Session.userId]);
  }

  Future<void> deleteGoal(int id) async {
    final db = await _helper.database;
    await db.delete('goals', where: 'id = ? AND user_id = ?', whereArgs: [id, Session.userId]);
  }
}
