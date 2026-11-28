import 'package:flutter/material.dart';
import '../core/strings.dart';
import '../widgets/app_drawer.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../providers/budget_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/empty_state.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_screen.dart';
import 'ai_insights_screen.dart';
import 'settings_screen.dart';
import '../widgets/goals_summary_card.dart';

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
    final name = context.watch<SettingsProvider>().name ?? tr('there');
    final now = DateTime.now();
    final monthIncome = tx.monthIncome(now);
    final monthExpense = tx.monthExpense(now);
    final totalBudget = budgets.limits.values.fold(0, (a, b) => a + b);

    return Scaffold(
      drawer: AppDrawer(),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_greeting(), style: Theme.of(context).textTheme.bodyMedium),
            Text('$name \u{1F44B}', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.settings_outlined),
            tooltip: tr('Settings'),
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => SettingsScreen())),
          ),
        ],
      ),
      body: tx.loading
          ? Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.all(16),
              children: [
                _BalanceCard(balance: tx.balance, month: monthLabel(now)),
                SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _StatCard(label: tr('Income'), amount: monthIncome, color: AppColors.income, icon: Icons.arrow_downward)),
                    SizedBox(width: 12),
                    Expanded(child: _StatCard(label: tr('Expenses'), amount: monthExpense, color: AppColors.expense, icon: Icons.arrow_upward)),
                  ],
                ),
                if (totalBudget > 0) ...[
                  SizedBox(height: 12),
                  _BudgetLeftCard(spent: monthExpense, total: totalBudget),
                ],
                if (monthExpense > 0) ...[
                  SizedBox(height: 12),
                  _TopSpendingCard(totals: tx.categoryTotals(now), total: monthExpense),
                ],
                SizedBox(height: 12),
                _AiCard(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => AiInsightsScreen())),
                ),
                SizedBox(height: 12),
                GoalsSummaryCard(),
                SizedBox(height: 20),
                Text(tr('Recent transactions'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                SizedBox(height: 4),
                if (tx.items.isEmpty)
                  EmptyState(
                    icon: Icons.receipt_long,
                    message: tr('No transactions yet.\nAdd your first one.'),
                    buttonText: tr('Add transaction'),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => AddEditTransactionScreen())),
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
                SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline, size: 14, color: Colors.grey.shade600),
                    SizedBox(width: 4),
                    Text(tr('Your data stays on this device.'),
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ],
                ),
                SizedBox(height: 80),
              ],
            ),
    );
  }
}

class _BalanceCard extends StatelessWidget {
  final int balance;
  final String month;
  const _BalanceCard({required this.balance, required this.month});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.dark.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(tr('Total Balance'), style: TextStyle(color: Colors.white70)),
              Spacer(),
              Icon(Icons.account_balance_wallet_outlined, color: Colors.white70),
            ],
          ),
          SizedBox(height: 6),
          Text(formatMoney(balance),
              style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
          SizedBox(height: 6),
          Text(month, style: TextStyle(color: Colors.white70, fontSize: 12)),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final int amount;
  final Color color;
  final IconData icon;
  const _StatCard({required this.label, required this.amount, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(icon, color: color, size: 18),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('{0} (month)', [tr(label)]), style: TextStyle(fontSize: 12)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(formatMoney(amount),
                        style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 16)),
                  ),
                ],
              ),
            ),
          ],
        ),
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
        padding: EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              left >= 0
                  ? tr('Budget left this month: {0}', [formatMoney(left)])
                  : tr('Over budget by {0}', [formatMoney(-left)]),
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
            SizedBox(height: 8),
            LinearProgressIndicator(
              value: usage.clamp(0, 1).toDouble(),
              color: color,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            SizedBox(height: 4),
            Text(tr('{0} of {1}', [formatMoney(spent), formatMoney(total)]),
                style: TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _TopSpendingCard extends StatelessWidget {
  final Map<String, int> totals;
  final int total;
  const _TopSpendingCard({required this.totals, required this.total});

  @override
  Widget build(BuildContext context) {
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.take(3);
    return Card(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Top spending this month'), style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 12),
            for (final e in top)
              Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(categoryInfo(e.key).icon, size: 18, color: categoryInfo(e.key).color),
                        SizedBox(width: 8),
                        Expanded(child: Text(trCat(e.key))),
                        Text(formatMoney(e.value), style: TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                    SizedBox(height: 4),
                    LinearProgressIndicator(
                      value: e.value / total,
                      color: categoryInfo(e.key).color,
                      backgroundColor: categoryInfo(e.key).color.withValues(alpha: 0.15),
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AiCard extends StatelessWidget {
  final VoidCallback onTap;
  const _AiCard({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: context.softBg,
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: AppColors.primary,
          child: Icon(Icons.auto_awesome, color: Colors.white),
        ),
        title: Text(tr('AI Spending Insights'), style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(tr('Get personal advice on your spending')),
        trailing: Icon(Icons.chevron_right),
      ),
    );
  }
}
