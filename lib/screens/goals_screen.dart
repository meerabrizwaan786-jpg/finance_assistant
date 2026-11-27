import 'package:flutter/material.dart';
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
        title: const Text('New savings goal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Goal name (e.g. New laptop)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: targetCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: _digits,
              decoration: const InputDecoration(labelText: 'Target amount', prefixText: 'Rs. '),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Create')),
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
          decoration: const InputDecoration(labelText: 'Amount', prefixText: 'Rs. '),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'withdraw'), child: const Text('Withdraw')),
          FilledButton(onPressed: () => Navigator.pop(c, 'add'), child: const Text('Add money')),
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
        content: Text('Congratulations! You reached your goal "${g.name}"'),
      ));
    }
  }

  Future<void> _delete(BuildContext context, Goal g) async {
    final goals = context.read<GoalsProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this goal?'),
        content: Text('"${g.name}" and its progress will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) await goals.remove(g);
  }

  @override
  Widget build(BuildContext context) {
    final goals = context.watch<GoalsProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Savings goals')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newGoal(context),
        icon: const Icon(Icons.flag),
        label: const Text('New goal'),
      ),
      body: goals.goals.isEmpty
          ? const EmptyState(
              icon: Icons.flag_outlined,
              message: 'No savings goals yet.\nCreate one, like "New laptop" or "Eid shopping".',
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                Card(
                  color: AppColors.light,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text('Total saved for goals: ${formatMoney(goals.totalSaved)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.dark)),
                  ),
                ),
                const SizedBox(height: 8),
                for (final g in goals.goals)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(g.reached ? Icons.emoji_events : Icons.flag,
                                  color: g.reached ? AppColors.warning : AppColors.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(g.name,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              ),
                              Text('${(g.progress * 100).round()}%',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                              IconButton(
                                icon: const Icon(Icons.delete_outline),
                                tooltip: 'Delete goal',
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
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Text('${formatMoney(g.saved)} of ${formatMoney(g.target)}',
                                  style: const TextStyle(fontSize: 13)),
                              const Spacer(),
                              Text(
                                g.reached ? 'Goal reached!' : '${formatMoney(g.remaining)} to go',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: g.reached ? AppColors.income : Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.tonalIcon(
                              onPressed: () => _changeMoney(context, g),
                              icon: const Icon(Icons.savings_outlined),
                              label: const Text('Add / withdraw'),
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
