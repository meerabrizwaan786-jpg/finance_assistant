import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/strings.dart';
import '../providers/budget_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/app_drawer.dart';
import '../widgets/budget_alerts_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/goals_summary_card.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_screen.dart';
import 'goals_screen.dart';
import 'main_shell.dart';
import 'recurring_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return tr('Good morning');
    if (h < 17) return tr('Good afternoon');
    return tr('Good evening');
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final budgets = context.watch<BudgetProvider>();
    final name = context.watch<SettingsProvider>().name ?? '';
    final now = DateTime.now();
    final monthIncome = tx.monthIncome(now);
    final monthExpense = tx.monthExpense(now);
    final totalBudget = budgets.limits.values.fold(0, (a, b) => a + b);

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(_greeting(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
                const SizedBox(width: 6),
                Icon(now.hour < 17 ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
                    color: const Color(0xFFFFB300), size: 20),
              ],
            ),
            Text('${tr('Today')}, ${formatDate(now)}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
              child: CircleAvatar(
                radius: 20,
                backgroundColor: context.softBg,
                child: Text(
                  name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                  style: TextStyle(color: context.strongText, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
            ),
          ),
        ],
      ),
      body: tx.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _BalanceCard(
                  balance: tx.balance,
                  income: monthIncome,
                  expense: monthExpense,
                  name: name,
                  month: monthLabel(now),
                ),
                const SizedBox(height: 14),
                const _QuickActions(),
                const SizedBox(height: 12),
                const BudgetAlertsCard(),
                if (totalBudget > 0) ...[
                  const SizedBox(height: 12),
                  _BudgetLeftCard(spent: monthExpense, total: totalBudget),
                ],
                if (monthExpense > 0) ...[
                  const SizedBox(height: 12),
                  _SpendingBreakdown(totals: tx.categoryTotals(now), total: monthExpense),
                ],
                const SizedBox(height: 12),
                const GoalsSummaryCard(),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(tr('Recent transactions'),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const Spacer(),
                    if (tx.items.isNotEmpty)
                      TextButton(
                        onPressed: () => MainShell.tab.value = 1,
                        style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [Text(tr('View all')), const Icon(Icons.chevron_right, size: 18)],
                        ),
                      ),
                  ],
                ),
                if (tx.items.isEmpty)
                  EmptyState(
                    icon: Icons.receipt_long,
                    message: tr('No transactions yet.\nAdd your first one.'),
                    buttonText: tr('Add transaction'),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const AddEditTransactionScreen())),
                  )
                else
                  Card(
                    child: Column(
                      children: tx.recent
                          .map((t) => TransactionTile(
                                t: t,
                                onTap: () => Navigator.push(context,
                                    MaterialPageRoute(builder: (_) => AddEditTransactionScreen(existing: t))),
                              ))
                          .toList(),
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline, size: 14, color: Colors.grey.shade600),
                    const SizedBox(width: 4),
                    Text(tr('Your data is saved securely in the cloud.'),
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ],
                ),
                const SizedBox(height: 90), // space for the bottom bar
              ],
            ),
    );
  }
}

/// Bank-card style balance card.
class _BalanceCard extends StatelessWidget {
  final int balance;
  final int income;
  final int expense;
  final String name;
  final String month;
  const _BalanceCard({
    required this.balance,
    required this.income,
    required this.expense,
    required this.name,
    required this.month,
  });

  Widget _mini(IconData icon, String label, String value) {
    return Expanded(
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: Colors.white24,
            child: Icon(icon, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(value,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.blue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(tr('Available Balance'), style: const TextStyle(color: Colors.white70)),
              const Spacer(),
              const Icon(Icons.credit_card, color: Color(0xFFFFD54F), size: 28),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(formatMoney(balance),
                style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _mini(Icons.arrow_downward, tr('Income'), formatMoney(income)),
              const SizedBox(width: 12),
              _mini(Icons.arrow_upward, tr('Expenses'), formatMoney(expense)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Card Holder'), style: const TextStyle(color: Colors.white60, fontSize: 11)),
                    Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              Text(month, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Row of pill buttons for common actions.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    Widget chip(IconData icon, String label, VoidCallback onTap) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: ActionChip(
            avatar: Icon(icon, size: 18, color: AppColors.accent),
            label: Text(tr(label)),
            onPressed: onTap,
            shape: StadiumBorder(side: BorderSide(color: Colors.grey.shade300)),
          ),
        );

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip(Icons.remove_circle_outline, 'Add expense', () => open(const AddEditTransactionScreen())),
          chip(Icons.add_circle_outline, 'Add income',
              () => open(const AddEditTransactionScreen(initialType: 'income'))),
          chip(Icons.savings_outlined, 'Budget', () => MainShell.tab.value = 3),
          chip(Icons.flag_outlined, 'Savings goals', () => open(const GoalsScreen())),
          chip(Icons.autorenew, 'Recurring transactions', () => open(const RecurringScreen())),
        ],
      ),
    );
  }
}

class _BudgetLeftCard extends StatelessWidget {
  final int spent;
  final int total;
  const _BudgetLeftCard({required this.spent, required this.total});

  @override
  Widget build(BuildContext context) {
    final usage = spent / total;
    final left = total - spent;
    final color = usage >= 1
        ? AppColors.expense
        : usage >= 0.8
            ? AppColors.warning
            : AppColors.income;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              left >= 0
                  ? tr('Budget left this month: {0}', [formatMoney(left)])
                  : tr('Over budget by {0}', [formatMoney(-left)]),
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: usage.clamp(0, 1).toDouble(),
              color: color,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 4),
            Text(tr('{0} of {1}', [formatMoney(spent), formatMoney(total)]),
                style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

/// Category list with amounts next to a small pie chart.
class _SpendingBreakdown extends StatelessWidget {
  final Map<String, int> totals;
  final int total;
  const _SpendingBreakdown({required this.totals, required this.total});

  @override
  Widget build(BuildContext context) {
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final grey = TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.bold);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Spending breakdown'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Row(children: [
                        Expanded(child: Text(tr('Label'), style: grey)),
                        Text(tr('Amount'), style: grey),
                      ]),
                      const Divider(height: 12),
                      for (final e in sorted.take(6))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                    color: categoryInfo(e.key).color, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(trCat(e.key),
                                    style: const TextStyle(fontSize: 13),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                              ),
                              Text(formatMoney(e.value),
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 120,
                  height: 120,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 22,
                      sections: [
                        for (final e in sorted)
                          PieChartSectionData(
                            value: e.value.toDouble(),
                            color: categoryInfo(e.key).color,
                            radius: 36,
                            showTitle: false,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
