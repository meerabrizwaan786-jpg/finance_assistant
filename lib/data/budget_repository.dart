import '../models/budget.dart';
import 'firestore_db.dart';

/// Cloud Firestore reads and writes for budgets (users/{uid}/budgets).
/// The category name is the document id, so each category has one limit.
class BudgetRepository {
  static const _name = 'budgets';

  String _docId(String category) => category.replaceAll('/', '_');

  Future<List<Budget>> getAll() async {
    final rows = await FirestoreDb.readAll(_name);
    final list = rows.map(Budget.fromMap).toList()..sort((a, b) => a.category.compareTo(b.category));
    return list;
  }

  Future<void> save(Budget b) =>
      FirestoreDb.write(FirestoreDb.col(_name).doc(_docId(b.category)).set(b.toMap()));

  Future<void> delete(String category) =>
      FirestoreDb.write(FirestoreDb.col(_name).doc(_docId(category)).delete());
}
