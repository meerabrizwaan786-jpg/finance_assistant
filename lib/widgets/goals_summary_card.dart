import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../providers/goals_provider.dart';
import '../screens/goals_screen.dart';

/// Small card on Home that shows savings goals progress.
class GoalsSummaryCard extends StatelessWidget {
  const GoalsSummaryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final goals = context.watch<GoalsProvider>().goals;
    void open() => Navigator.push(
        context, MaterialPageRoute(builder: (_) => const GoalsScreen()));

    if (goals.isEmpty) {
      return Card(
        child: ListTile(
          onTap: open,
          leading: const CircleAvatar(
            backgroundColor: AppColors.light,
            child: Icon(Icons.flag_outlined, color: AppColors.primary),
          ),
          title: const Text('Savings goals', style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: const Text('Save for something, like a new laptop'),
          trailing: const Icon(Icons.chevron_right),
        ),
      );
    }

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: open,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Text('Savings goals', style: TextStyle(fontWeight: FontWeight.bold)),
                  Spacer(),
                  Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 8),
              for (final g in goals.take(2))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          Text('${formatMoney(g.saved)} / ${formatMoney(g.target)}',
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: g.progress,
                        minHeight: 6,
                        color: g.reached ? AppColors.income : AppColors.primary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
