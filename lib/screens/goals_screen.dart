import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/goal.dart';
import '../providers/goals_provider.dart';
import '../widgets/empty_state.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  static final _digits = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(9),
  ];

  Future<void> _newGoal(BuildContext context) async {
    final goals = context.read<GoalsProvider>();
    final nameCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('New savings goal')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: tr('Goal name (e.g. New laptop)')),
            ),
            SizedBox(height: 12),
            TextField(
              controller: targetCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: _digits,
              decoration: InputDecoration(labelText: tr('Target amount'), prefixText: 'Rs. '),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Create'))),
        ],
      ),
    );
    final target = int.tryParse(targetCtrl.text) ?? 0;
    if (ok == true && nameCtrl.text.trim().isNotEmpty && target > 0) {
      await goals.add(nameCtrl.text, target);
    }
  }

  Future<void> _changeMoney(BuildContext context, Goal g) async {
    final goals = context.read<GoalsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ctrl = TextEditingController();
    final action = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(g.name),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: _digits,
          decoration: InputDecoration(labelText: tr('Amount'), prefixText: 'Rs. '),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'withdraw'), child: Text(tr('Withdraw'))),
          FilledButton(onPressed: () => Navigator.pop(c, 'add'), child: Text(tr('Add money'))),
        ],
      ),
    );
    final amount = int.tryParse(ctrl.text) ?? 0;
    if (amount <= 0 || action == null) return;
    final wasReached = g.reached;
    await goals.changeSaved(g, action == 'add' ? amount : -amount);
    if (action == 'add' && !wasReached && g.saved + amount >= g.target) {
      messenger.showSnackBar(SnackBar(
        backgroundColor: AppColors.income,
        content: Text(tr('Congratulations! You reached your goal "{0}"', [g.name])),
      ));
    }
  }

  Future<void> _delete(BuildContext context, Goal g) async {
    final goals = context.read<GoalsProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete this goal?')),
        content: Text(tr('"{0}" and its progress will be removed.', [g.name])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Delete'))),
        ],
      ),
    );
    if (ok == true) await goals.remove(g);
  }

  @override
  Widget build(BuildContext context) {
    final goals = context.watch<GoalsProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(tr('Savings goals'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newGoal(context),
        icon: Icon(Icons.flag),
        label: Text(tr('New goal')),
      ),
      body: goals.goals.isEmpty
          ? EmptyState(
              icon: Icons.flag_outlined,
              message: tr('No savings goals yet.\nCreate one, like "New laptop" or "Eid shopping".'),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                Card(
                  color: context.softBg,
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(tr('Total saved for goals: {0}', [formatMoney(goals.totalSaved)]),
                        style: TextStyle(fontWeight: FontWeight.bold, color: context.strongText)),
                  ),
                ),
                SizedBox(height: 8),
                for (final g in goals.goals)
                  Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(g.reached ? Icons.emoji_events : Icons.flag,
                                  color: g.reached ? AppColors.warning : AppColors.primary),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(g.name,
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              ),
                              Text('${(g.progress * 100).round()}%',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                              IconButton(
                                icon: Icon(Icons.delete_outline),
                                tooltip: tr('Delete goal'),
                                onPressed: () => _delete(context, g),
                              ),
                            ],
                          ),
                          LinearProgressIndicator(
                            value: g.progress,
                            minHeight: 10,
                            color: g.reached ? AppColors.income : AppColors.primary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          SizedBox(height: 8),
                          Row(
                            children: [
                              Text(tr('{0} of {1}', [formatMoney(g.saved), formatMoney(g.target)]),
                                  style: TextStyle(fontSize: 13)),
                              Spacer(),
                              Text(
                                g.reached ? tr('Goal reached!') : tr('{0} to go', [formatMoney(g.remaining)]),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: g.reached ? AppColors.income : Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.tonalIcon(
                              onPressed: () => _changeMoney(context, g),
                              icon: Icon(Icons.savings_outlined),
                              label: Text(tr('Add / withdraw')),
                            ),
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
