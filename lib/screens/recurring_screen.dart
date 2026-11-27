import 'package:flutter/material.dart';
import '../core/strings.dart';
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
        title: Text(tr('Stop this recurring transaction?')),
        content: Text(tr('Transactions that were already added will stay in your history.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Stop'))),
        ],
      ),
    );
    if (ok == true) await provider.remove(r);
  }

  @override
  Widget build(BuildContext context) {
    final rules = context.watch<RecurringProvider>().rules;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Recurring transactions'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => AddRecurringScreen())),
        icon: Icon(Icons.add),
        label: Text(tr('Add recurring')),
      ),
      body: rules.isEmpty
          ? EmptyState(
              icon: Icons.autorenew,
              message: tr('No recurring transactions yet.\nAdd rent, fees, salary or subscriptions once and they are added automatically every month.'),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                Card(
                  color: context.softBg,
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(tr('Each item is added to your transactions automatically on its day every month, when you open the app.')),
                  ),
                ),
                SizedBox(height: 8),
                for (final r in rules)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: categoryInfo(r.category).color.withValues(alpha: 0.15),
                        child: Icon(categoryInfo(r.category).icon, color: categoryInfo(r.category).color),
                      ),
                      title: Text((r.note ?? '').isEmpty ? trCat(r.category) : r.note!,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(tr('{0} | every month on day {1}', [trCat(r.category), r.dayOfMonth])),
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
                            icon: Icon(Icons.delete_outline),
                            tooltip: tr('Stop'),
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
