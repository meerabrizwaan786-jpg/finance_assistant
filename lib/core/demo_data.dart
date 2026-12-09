import 'dart:math';
import '../data/transaction_repository.dart';
import '../models/transaction.dart';

/// Inserts realistic sample data for last month and this month.
Future<void> insertDemoData() async {
  final repo = TransactionRepository();
  final items = <TransactionModel>[];
  final r = Random(7);
  final now = DateTime.now();
  final thisMonth = DateTime(now.year, now.month, 1);
  final lastMonth = DateTime(now.year, now.month - 1, 1);

  const samples = [
    ('Food', 'Lunch', 300, 1200),
    ('Food', 'Groceries', 1500, 4000),
    ('Transport', 'Careem ride', 250, 900),
    ('Transport', 'Fuel', 1000, 3000),
    ('Shopping', 'Clothes', 2000, 6000),
    ('Bills', 'Mobile package', 500, 1500),
    ('Education', 'Books', 800, 2500),
    ('Entertainment', 'Cinema', 800, 1500),
    ('Health', 'Medicine', 400, 1500),
  ];

  for (final m in [lastMonth, thisMonth]) {
    final isThisMonth = m == thisMonth;
    final days = isThisMonth ? now.day : DateTime(m.year, m.month + 1, 0).day;

    items.add(TransactionModel(
        type: 'income', amount: 60000, category: 'Salary',
        date: m, note: 'Monthly salary'));
    items.add(TransactionModel(
        type: 'income', amount: 8000, category: 'Freelance',
        date: DateTime(m.year, m.month, min(10, days)), note: 'Logo design'));
    items.add(TransactionModel(
        type: 'expense', amount: 4500, category: 'Bills',
        date: DateTime(m.year, m.month, min(5, days)), note: 'Electricity bill'));

    final count = isThisMonth ? 16 : 12; // a bit more spending this month
    for (var i = 0; i < count; i++) {
      final s = samples[r.nextInt(samples.length)];
      final amount = ((s.$3 + r.nextInt(s.$4 - s.$3)) ~/ 50) * 50;
      items.add(TransactionModel(
        type: 'expense',
        amount: amount,
        category: s.$1,
        note: s.$2,
        date: DateTime(m.year, m.month, 1 + r.nextInt(days)),
      ));
    }
  }
  // One batch write to Cloud Firestore instead of ~30 separate writes
  await repo.insertMany(items);
}
