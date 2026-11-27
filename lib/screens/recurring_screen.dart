import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../models/recurring.dart';
import '../providers/recurring_provider.dart';
import '../widgets/empty_state.dart';
import 'add_recurring_screen.dart';

class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  Future<void> _delete(BuildContext context, RecurringRule r) async {
    final provider = context.read<RecurringProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Stop this recurring transaction?'),
        content: const Text('Transactions that were already added will stay in your history.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Stop')),
        ],
      ),
    );
    if (ok == true) await provider.remove(r);
  }

  @override
  Widget build(BuildContext context) {
    final rules = context.watch<RecurringProvider>().rules;

    return Scaffold(
      appBar: AppBar(title: const Text('Recurring transactions')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => const AddRecurringScreen())),
        icon: const Icon(Icons.add),
        label: const Text('Add recurring'),
      ),
      body: rules.isEmpty
          ? const EmptyState(
              icon: Icons.autorenew,
              message: 'No recurring transactions yet.\n'
                  'Add rent, fees, salary or subscriptions once and they are added automatically every month.',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                const Card(
                  color: AppColors.light,
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('Each item is added to your transactions automatically on its day every month, when you open the app.'),
                  ),
                ),
                const SizedBox(height: 8),
                for (final r in rules)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: categoryInfo(r.category).color.withValues(alpha: 0.15),
                        child: Icon(categoryInfo(r.category).icon, color: categoryInfo(r.category).color),
                      ),
                      title: Text((r.note ?? '').isEmpty ? r.category : r.note!,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${r.category} | every month on day ${r.dayOfMonth}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${r.isIncome ? '+' : '-'} ${formatMoney(r.amount)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: r.isIncome ? AppColors.income : AppColors.expense,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: 'Stop',
                            onPressed: () => _delete(context, r),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
