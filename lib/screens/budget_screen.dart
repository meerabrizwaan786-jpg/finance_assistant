import 'package:flutter/material.dart';
import '../core/strings.dart';
import '../widgets/app_drawer.dart';
import '../widgets/budget_alerts_card.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../providers/budget_provider.dart';
import '../providers/transaction_provider.dart';

class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  Color _colorFor(double usage) {
    if (usage >= 1) return AppColors.expense;
    if (usage >= 0.8) return AppColors.warning;
    return AppColors.income;
  }

  Future<void> _editLimit(BuildContext context, String category, int? current) async {
    final budgets = context.read<BudgetProvider>();
    final ctrl = TextEditingController(text: current?.toString() ?? '');
    final action = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('{0} budget', [trCat(category)])),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(9),
          ],
          decoration: InputDecoration(labelText: tr('Monthly limit'), prefixText: 'Rs. '),
        ),
        actions: [
          if (current != null)
            TextButton(onPressed: () => Navigator.pop(c, 'remove'), child: Text(tr('Remove'))),
          TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: Text(tr('Save'))),
        ],
      ),
    );
    if (action == 'save') {
      final v = int.tryParse(ctrl.text);
      if (v != null && v > 0) await budgets.setLimit(category, v);
    } else if (action == 'remove') {
      await budgets.remove(category);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final budgets = context.watch<BudgetProvider>();
    final now = DateTime.now();
    final spentMap = tx.categoryTotals(now);

    final totalLimit = budgets.limits.values.fold(0, (a, b) => a + b);
    final totalSpentBudgeted = budgets.limits.keys.fold(0, (s, c) => s + (spentMap[c] ?? 0));

    return Scaffold(
      drawer: AppDrawer(),
      appBar: AppBar(title: Text(tr('Budget'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 90),
        children: [
          BudgetAlertsCard(),
          Card(
            color: context.softBg,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(monthLabel(now), style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text(
                    totalLimit == 0
                        ? tr('Tap a category to set a monthly limit. You will get an alert at 80% and 100%.')
                        : tr('Spent {0} of {1} budgeted', [formatMoney(totalSpentBudgeted), formatMoney(totalLimit)]),
                  ),
                  if (totalLimit > 0) ...[
                    SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: (totalSpentBudgeted / totalLimit).clamp(0, 1).toDouble(),
                      color: _colorFor(totalSpentBudgeted / totalLimit),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(height: 8),
          for (final c in expenseCategories)
            _BudgetRow(
              info: c,
              spent: spentMap[c.name] ?? 0,
              limit: budgets.limitFor(c.name),
              colorFor: _colorFor,
              onTap: () => _editLimit(context, c.name, budgets.limitFor(c.name)),
            ),
        ],
      ),
    );
  }
}

class _BudgetRow extends StatelessWidget {
  final CategoryInfo info;
  final int spent;
  final int? limit;
  final Color Function(double) colorFor;
  final VoidCallback onTap;

  _BudgetRow({
    required this.info,
    required this.spent,
    required this.limit,
    required this.colorFor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l = limit;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: info.color.withValues(alpha: 0.15),
                    child: Icon(info.icon, color: info.color, size: 20),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(trCat(info.name), style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  if (l == null)
                    TextButton(onPressed: onTap, child: Text(tr('Set limit')))
                  else
                    Text(
                      '${(spent / l * 100).round()}%',
                      style: TextStyle(fontWeight: FontWeight.bold, color: colorFor(spent / l)),
                    ),
                ],
              ),
              if (l == null)
                Padding(
                  padding: EdgeInsets.only(top: 4, left: 48),
                  child: Text(tr('Spent {0} this month - no limit set', [formatMoney(spent)]),
                      style: TextStyle(fontSize: 12)),
                )
              else ...[
                SizedBox(height: 10),
                LinearProgressIndicator(
                  value: (spent / l).clamp(0, 1).toDouble(),
                  color: colorFor(spent / l),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                ),
                SizedBox(height: 6),
                Row(
                  children: [
                    Text(tr('{0} of {1}', [formatMoney(spent), formatMoney(l)]),
                        style: TextStyle(fontSize: 12)),
                    Spacer(),
                    Text(
                      spent <= l
                          ? tr('{0} left', [formatMoney(l - spent)])
                          : tr('Over by {0}', [formatMoney(spent - l)]),
                      style: TextStyle(fontSize: 12, color: colorFor(spent / l)),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
