import 'package:flutter_test/flutter_test.dart';
import 'package:finance_assistant/core/constants.dart';
import 'package:finance_assistant/core/formatters.dart';
import 'package:finance_assistant/core/validators.dart';
import 'package:finance_assistant/providers/budget_provider.dart';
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

  group('Name validation', () {
    test('accepts letters and spaces', () {
      expect(validateName('Meerab Rizwan'), isNull);
      expect(validateName('\u0645\u06CC\u0631\u0628'), isNull); // Urdu letters
    });

    test('rejects numbers', () {
      expect(validateName('Meerab123'), 'Name cannot contain numbers');
      expect(validateName('12345'), 'Name cannot contain numbers');
    });

    test('rejects symbols', () {
      expect(validateName('Meerab@!'), 'Name can only contain letters and spaces');
    });

    test('rejects empty names', () {
      expect(validateName('   '), 'Please enter your name');
    });

    test('cleans extra spaces', () {
      expect(cleanName('  Meerab   Rizwan '), 'Meerab Rizwan');
    });
  });

  group('Email and password validation', () {
    test('email', () {
      expect(validateEmail('meerab@test.com'), isNull);
      expect(validateEmail('meerab.test.com'), 'Please enter a valid email');
    });

    test('password length', () {
      expect(validatePassword('12345'), 'Password must be at least 6 characters');
      expect(validatePassword('123456'), isNull);
    });
  });

  group('Budget status', () {
    test('exceeded category shows how much over', () {
      const s = BudgetStatus('Food', 3000, 3500);
      expect(s.exceeded, true);
      expect(s.overBy, 500);
    });

    test('near the limit at 80% or more', () {
      const s = BudgetStatus('Shopping', 10000, 8500);
      expect(s.exceeded, false);
      expect(s.nearLimit, true);
      expect(s.left, 1500);
    });

    test('safe below 80%', () {
      const s = BudgetStatus('Bills', 10000, 5000);
      expect(s.exceeded, false);
      expect(s.nearLimit, false);
    });
  });
}
