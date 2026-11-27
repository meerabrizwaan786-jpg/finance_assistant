import 'package:flutter/material.dart';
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
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final budgets = context.watch<BudgetProvider>();
    final name = context.watch<SettingsProvider>().name ?? 'there';
    final now = DateTime.now();
    final monthIncome = tx.monthIncome(now);
    final monthExpense = tx.monthExpense(now);
    final totalBudget = budgets.limits.values.fold(0, (a, b) => a + b);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_greeting(), style: Theme.of(context).textTheme.bodyMedium),
            Text('$name \u{1F44B}', style: const TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: tx.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _BalanceCard(balance: tx.balance, month: monthLabel(now)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _StatCard(label: 'Income', amount: monthIncome, color: AppColors.income, icon: Icons.arrow_downward)),
                    const SizedBox(width: 12),
                    Expanded(child: _StatCard(label: 'Expenses', amount: monthExpense, color: AppColors.expense, icon: Icons.arrow_upward)),
                  ],
                ),
                if (totalBudget > 0) ...[
                  const SizedBox(height: 12),
                  _BudgetLeftCard(spent: monthExpense, total: totalBudget),
                ],
                if (monthExpense > 0) ...[
                  const SizedBox(height: 12),
                  _TopSpendingCard(totals: tx.categoryTotals(now), total: monthExpense),
                ],
                const SizedBox(height: 12),
                _AiCard(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const AiInsightsScreen())),
                ),
                const SizedBox(height: 12),
                const GoalsSummaryCard(),
                const SizedBox(height: 20),
                Text('Recent transactions',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                if (tx.items.isEmpty)
                  EmptyState(
                    icon: Icons.receipt_long,
                    message: 'No transactions yet.\nAdd your first one.',
                    buttonText: 'Add transaction',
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
                    Text('Your data stays on this device.',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ],
                ),
                const SizedBox(height: 80),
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
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.dark.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Text('Total Balance', style: TextStyle(color: Colors.white70)),
              Spacer(),
              Icon(Icons.account_balance_wallet_outlined, color: Colors.white70),
            ],
          ),
          const SizedBox(height: 6),
          Text(formatMoney(balance),
              style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Text(month, style: const TextStyle(color: Colors.white70, fontSize: 12)),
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
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$label (month)', style: const TextStyle(fontSize: 12)),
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
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              left >= 0
                  ? 'Budget left this month: ${formatMoney(left)}'
                  : 'Over budget by ${formatMoney(-left)}',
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
            Text('${formatMoney(spent)} of ${formatMoney(total)}',
                style: const TextStyle(fontSize: 12)),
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Top spending this month', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            for (final e in top)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(categoryInfo(e.key).icon, size: 18, color: categoryInfo(e.key).color),
                        const SizedBox(width: 8),
                        Expanded(child: Text(e.key)),
                        Text(formatMoney(e.value), style: const TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 4),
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
      color: AppColors.light,
      child: ListTile(
        onTap: onTap,
        leading: const CircleAvatar(
          backgroundColor: AppColors.primary,
          child: Icon(Icons.auto_awesome, color: Colors.white),
        ),
        title: const Text('AI Spending Insights', style: TextStyle(fontWeight: FontWeight.bold)),
        subtitle: const Text('Get personal advice on your spending'),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
