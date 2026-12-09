import '../models/goal.dart';
import '../models/recurring.dart';
import 'firestore_db.dart';

/// Cloud Firestore reads and writes for recurring transactions
/// (users/{uid}/recurring) and savings goals (users/{uid}/goals).
class PlanningRepository {
  // ---------- Recurring ----------
  Future<List<RecurringRule>> getRecurring() async {
    final rows = await FirestoreDb.readAll('recurring');
    final list = rows.map(RecurringRule.fromMap).toList();
    list.sort((a, b) {
      final byDay = a.dayOfMonth.compareTo(b.dayOfMonth);
      return byDay != 0 ? byDay : (a.id ?? 0).compareTo(b.id ?? 0);
    });
    return list;
  }

  Future<void> insertRecurring(RecurringRule r) {
    final map = r.toMap()..remove('id');
    return FirestoreDb.write(FirestoreDb.col('recurring').doc('${FirestoreDb.newId()}').set(map));
  }

  Future<void> deleteRecurring(int id) =>
      FirestoreDb.write(FirestoreDb.col('recurring').doc('$id').delete());

  Future<void> setLastAdded(int id, String month) =>
      FirestoreDb.write(FirestoreDb.col('recurring').doc('$id').update({'last_added': month}));

  // ---------- Goals ----------
  Future<List<Goal>> getGoals() async {
    final rows = await FirestoreDb.readAll('goals');
    return rows.map(Goal.fromMap).toList()..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
  }

  Future<void> insertGoal(Goal g) {
    final map = g.toMap()..remove('id');
    return FirestoreDb.write(FirestoreDb.col('goals').doc('${FirestoreDb.newId()}').set(map));
  }

  Future<void> updateSaved(int id, int saved) =>
      FirestoreDb.write(FirestoreDb.col('goals').doc('$id').update({'saved': saved}));

  Future<void> deleteGoal(int id) => FirestoreDb.write(FirestoreDb.col('goals').doc('$id').delete());
}
