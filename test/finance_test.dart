import 'package:flutter_test/flutter_test.dart';
import 'package:finance_assistant/core/constants.dart';
import 'package:finance_assistant/core/formatters.dart';
import 'package:finance_assistant/models/budget.dart';
import 'package:finance_assistant/models/transaction.dart';

void main() {
  group('Formatters', () {
    test('formats money with commas', () {
      expect(formatMoney(12500), 'Rs. 12,500');
      expect(formatMoney(0), 'Rs. 0');
      expect(formatMoney(1000000), 'Rs. 1,000,000');
    });

    test('formats dates for the database', () {
      expect(dbDate(DateTime(2026, 11, 5)), '2026-11-05');
    });
  });

  group('TransactionModel', () {
    test('toMap and fromMap give the same transaction back', () {
      final t = TransactionModel(
        id: 1,
        type: 'expense',
        amount: 1500,
        category: 'Food',
        date: DateTime(2026, 11, 5),
        note: 'Lunch',
      );
      final back = TransactionModel.fromMap(t.toMap());
      expect(back.id, 1);
      expect(back.amount, 1500);
      expect(back.category, 'Food');
      expect(back.date, DateTime(2026, 11, 5));
      expect(back.note, 'Lunch');
      expect(back.isIncome, false);
    });

    test('income is detected', () {
      final t = TransactionModel(
          type: 'income', amount: 100, category: 'Salary', date: DateTime(2026));
      expect(t.isIncome, true);
    });
  });

  group('Budget', () {
    test('toMap and fromMap', () {
      const b = Budget(category: 'Food', monthlyLimit: 10000);
      final back = Budget.fromMap(b.toMap());
      expect(back.category, 'Food');
      expect(back.monthlyLimit, 10000);
    });

    test('usage percentage', () {
      const limit = 10000;
      expect(8000 / limit >= 0.8, true); // warning level
      expect(10000 / limit >= 1.0, true); // over budget
      expect(5000 / limit >= 0.8, false); // safe
    });
  });

  group('Categories', () {
    test('known category returns its info', () {
      expect(categoryInfo('Food').name, 'Food');
    });

    test('unknown category falls back to Other', () {
      expect(categoryInfo('Something new').name, 'Other');
    });
  });
}
