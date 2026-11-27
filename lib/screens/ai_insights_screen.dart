import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../providers/budget_provider.dart';
import '../providers/insights_provider.dart';
import '../providers/transaction_provider.dart';
import 'ask_ai_screen.dart';

class AiInsightsScreen extends StatelessWidget {
  const AiInsightsScreen({super.key});

  static Map<String, List<String>> _parse(String text) {
    const headings = {
      'overview': 'Overview',
      'what i noticed': 'What I noticed',
      'what to do next': 'What to do next',
    };
    final result = <String, List<String>>{};
    String? current;
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      final clean = line
          .replaceAll(RegExp(r'[#*:]'), '')
          .replaceFirst(RegExp(r'^\d+\.\s*'), '')
          .trim()
          .toLowerCase();
      if (headings.containsKey(clean)) {
        final h = headings[clean]!;
        current = h;
        result[h] = [];
        continue;
      }
      if (line.isEmpty || current == null) continue;
      result[current]!.add(line.replaceFirst(RegExp(r'^(\d+\.|[-*])\s*'), ''));
    }
    return result;
  }

  List<Widget> _resultCards(String text) {
    final sections = _parse(text);
    if (sections.isEmpty) {
      return [
        Card(child: Padding(padding: const EdgeInsets.all(16), child: SelectableText(text))),
      ];
    }
    const icons = {
      'Overview': Icons.insights,
      'What I noticed': Icons.visibility_outlined,
      'What to do next': Icons.checklist,
    };
    return sections.entries.map((e) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icons[e.key], color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text(e.key, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              const SizedBox(height: 8),
              for (final line in e.value)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(e.key == 'Overview' ? line : '\u2022 $line'),
                ),
            ],
          ),
        ),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final ins = context.watch<InsightsProvider>();
    final tx = context.watch<TransactionProvider>();
    final budgets = context.watch<BudgetProvider>();
    final tips = ins.ruleTips(tx, budgets);
    final hasData = tx.monthExpense(DateTime.now()) > 0;

    return Scaffold(
      appBar: AppBar(title: const Text('AI Insights')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text("Get personal advice based on this month's spending."),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_outline, size: 14, color: Colors.grey.shade600),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Only a short summary (totals by category) is sent. Your notes and single transactions never leave the phone.',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Offline tips
          Card(
            color: AppColors.light,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.lightbulb_outline, color: AppColors.dark),
                      SizedBox(width: 8),
                      Text('Quick tips', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final t in tips)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('\u2022 $t'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          FilledButton.icon(
            onPressed: (!hasData || ins.loading) ? null : () => ins.generate(tx, budgets),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            icon: const Icon(Icons.auto_awesome),
            label: Text(ins.result == null ? 'Generate AI insights' : 'Refresh AI insights'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AskAiScreen())),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
            icon: const Icon(Icons.chat_outlined),
            label: const Text('Ask AI a question'),
          ),

          if (ins.loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Analysing your spending...'),
                ],
              ),
            ),

          if (ins.error != null && !ins.loading)
            Card(
              color: Colors.red.shade50,
              margin: const EdgeInsets.only(top: 16),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.wifi_off, color: AppColors.expense),
                        const SizedBox(width: 8),
                        Expanded(child: Text(ins.error!)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => ins.generate(tx, budgets),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (ins.result != null && !ins.loading) ...[
            const SizedBox(height: 16),
            if (ins.generatedAt != null)
              Text(
                '${ins.fromCache ? 'Saved result from' : 'Updated'} '
                '${DateFormat('d MMM, h:mm a').format(ins.generatedAt!)}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            const SizedBox(height: 4),
            ..._resultCards(ins.result!),
          ],

          const SizedBox(height: 16),
          Text(
            'This is general guidance, not professional financial advice.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}
