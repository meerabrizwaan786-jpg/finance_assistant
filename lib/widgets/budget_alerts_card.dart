import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/strings.dart';
import '../providers/budget_provider.dart';
import '../providers/transaction_provider.dart';

/// Lists every category that is over budget (red) or above 80% (orange),
/// with the limit, amount spent and amount over. Rebuilds automatically
/// whenever a transaction or budget changes.
class BudgetAlertsCard extends StatelessWidget {
  const BudgetAlertsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final budgets = context.watch<BudgetProvider>();
    final statuses = budgets.statuses(tx.categoryTotals(DateTime.now()));
    final exceeded = statuses.where((s) => s.exceeded).toList();
    final near = statuses.where((s) => s.nearLimit).toList();
    if (exceeded.isEmpty && near.isEmpty) return const SizedBox.shrink();

    Widget row(BudgetStatus s) {
      final color = s.exceeded ? AppColors.expense : AppColors.warning;
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(s.exceeded ? Icons.error : Icons.warning_amber_rounded, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.exceeded
                        ? tr('You have exceeded your {0} budget.', [trCat(s.category)])
                        : tr('Your {0} budget is at {1}%.', [trCat(s.category), (s.usage * 100).round()]),
                    style: TextStyle(fontWeight: FontWeight.bold, color: color),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.exceeded
                        ? tr('Limit {0} | Spent {1} | Over by {2}',
                            [formatMoney(s.limit), formatMoney(s.spent), formatMoney(s.overBy)])
                        : tr('Limit {0} | Spent {1} | {2} left',
                            [formatMoney(s.limit), formatMoney(s.spent), formatMoney(s.left)]),
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      color: exceeded.isNotEmpty
          ? AppColors.expense.withValues(alpha: context.isDark ? 0.18 : 0.07)
          : AppColors.warning.withValues(alpha: context.isDark ? 0.18 : 0.07),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_active_outlined,
                    color: exceeded.isNotEmpty ? AppColors.expense : AppColors.warning),
                const SizedBox(width: 8),
                Text(
                  exceeded.isNotEmpty
                      ? tr('{0} categories over budget', [exceeded.length])
                      : tr('Budget alerts'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
            for (final s in exceeded) row(s),
            for (final s in near) row(s),
          ],
        ),
      ),
    );
  }
}
