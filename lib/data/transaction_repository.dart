import '../core/formatters.dart';
import '../models/transaction.dart';
import 'firestore_db.dart';

/// All Cloud Firestore reads and writes for transactions
/// (users/{uid}/transactions). Only the logged-in user's data is used.
class TransactionRepository {
  static const _name = 'transactions';

  Future<int> insert(TransactionModel t) async {
    final id = t.id ?? FirestoreDb.newId(); // keep the id when undoing a delete
    final map = t.toMap()..remove('id');
    await FirestoreDb.write(FirestoreDb.col(_name).doc('$id').set(map));
    return id;
  }

  /// Saves many transactions in one batch (used by demo data).
  Future<void> insertMany(List<TransactionModel> items) async {
    final batch = FirestoreDb.db.batch();
    for (final t in items) {
      final map = t.toMap()..remove('id');
      batch.set(FirestoreDb.col(_name).doc('${t.id ?? FirestoreDb.newId()}'), map);
    }
    await FirestoreDb.write(batch.commit());
  }

  Future<void> update(TransactionModel t) async {
    if (t.id == null) return;
    final map = t.toMap()..remove('id');
    await FirestoreDb.write(FirestoreDb.col(_name).doc('${t.id}').set(map));
  }

  /// Deletes exactly one transaction. Returns 1 when it was removed.
  Future<int> delete(int id) async {
    await FirestoreDb.write(FirestoreDb.col(_name).doc('$id').delete());
    return 1;
  }

  Future<void> deleteAll() => FirestoreDb.clear(_name);

  /// Newest first (by date, then by the time it was added).
  Future<List<TransactionModel>> getAll() async {
    final rows = await FirestoreDb.readAll(_name);
    final list = rows.map(TransactionModel.fromMap).toList();
    list.sort((a, b) {
      final byDate = dbDate(b.date).compareTo(dbDate(a.date));
      return byDate != 0 ? byDate : (b.id ?? 0).compareTo(a.id ?? 0);
    });
    return list;
  }

  /// Spending per category between start (included) and end (excluded).
  Future<Map<String, int>> categoryTotals(DateTime start, DateTime end) async {
    final from = dbDate(start), to = dbDate(end);
    final totals = <String, int>{};
    for (final t in await getAll()) {
      final d = dbDate(t.date);
      if (!t.isIncome && d.compareTo(from) >= 0 && d.compareTo(to) < 0) {
        totals[t.category] = (totals[t.category] ?? 0) + t.amount;
      }
    }
    return totals;
  }
}
