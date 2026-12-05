import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../core/strings.dart';
import '../services/ai_service.dart';
import 'budget_provider.dart';
import 'transaction_provider.dart';

class InsightsProvider extends ChangeNotifier {
  final _ai = AiService();

  bool loading = false;
  String? result;
  String? error;
  DateTime? generatedAt;
  bool fromCache = false;

  // The saved AI result belongs to one user
  String get _resultKey => 'last_insight_${Session.userId}';
  String get _timeKey => 'last_insight_time_${Session.userId}';

  void clear() {
    result = null;
    error = null;
    generatedAt = null;
    fromCache = false;
    notifyListeners();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    error = null;
    result = prefs.getString(_resultKey);
    final t = prefs.getString(_timeKey);
    generatedAt = t == null ? null : DateTime.tryParse(t);
    fromCache = result != null;
    notifyListeners();
  }

  /// Small summary sent to the AI. No notes or single transactions are sent.
  Map<String, dynamic> buildSummary(TransactionProvider tx, BudgetProvider budgets) {
    final now = DateTime.now();
    final prev = DateTime(now.year, now.month - 1);
    return {
      'period': monthLabel(now, english: true),
      'currency': 'PKR',
      'day_of_month': now.day,
      'days_in_month': DateTime(now.year, now.month + 1, 0).day,
      'total_income': tx.monthIncome(now),
      'total_expenses': tx.monthExpense(now),
      'by_category': tx.categoryTotals(now),
      'last_month_total_expenses': tx.monthExpense(prev),
      'last_month_by_category': tx.categoryTotals(prev),
      'budgets': budgets.limits,
      'transaction_count': tx.inMonth(now).length,
    };
  }

  /// Offline tips calculated on the phone (always available).
  List<String> ruleTips(TransactionProvider tx, BudgetProvider budgets) {
    final now = DateTime.now();
    final prev = DateTime(now.year, now.month - 1);
    final totals = tx.categoryTotals(now);
    final spent = tx.monthExpense(now);
    final income = tx.monthIncome(now);
    if (spent == 0) {
      return [tr('No expenses recorded this month yet. Add a few to get tips.')];
    }

    final tips = <String>[];
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.first;
    tips.add(tr('Your highest spending is {0}: {1} ({2}% of expenses).',
        [trCat(top.key), formatMoney(top.value), (top.value / spent * 100).round()]));

    if (income > 0) {
      final saved = income - spent;
      tips.add(saved >= 0
          ? tr('You have saved {0} ({1}% of income) this month.', [formatMoney(saved), (saved / income * 100).round()])
          : tr('You spent {0} more than you earned this month.', [formatMoney(-saved)]));
    }

    final prevTotals = tx.categoryTotals(prev);
    String? biggest;
    var biggestRise = 0;
    for (final e in totals.entries) {
      final rise = e.value - (prevTotals[e.key] ?? 0);
      if (rise > biggestRise) {
        biggestRise = rise;
        biggest = e.key;
      }
    }
    if (biggest != null && prevTotals.isNotEmpty) {
      tips.add(tr('{0} spending is up by {1} compared with last month.', [trCat(biggest), formatMoney(biggestRise)]));
    }

    for (final e in budgets.limits.entries) {
      final s = totals[e.key] ?? 0;
      if (s >= e.value) {
        tips.add(tr('{0} is over budget ({1} of {2}).', [trCat(e.key), formatMoney(s), formatMoney(e.value)]));
      } else if (s >= e.value * 0.8) {
        tips.add(tr('{0} has used {1}% of its budget.', [trCat(e.key), (s / e.value * 100).round()]));
      }
    }
    return tips;
  }

  Future<void> generate(TransactionProvider tx, BudgetProvider budgets) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      result = await _ai.getInsights(buildSummary(tx, budgets));
      generatedAt = DateTime.now();
      fromCache = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_resultKey, result!);
      await prefs.setString(_timeKey, generatedAt!.toIso8601String());
    } on TimeoutException {
      error = 'The request took too long. Check your internet and try again.';
    } on AiException catch (e) {
      error = e.message;
    } catch (e) {
      debugPrint('AI error: $e');
      error = 'Could not reach the AI. Check your internet connection and try again.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
