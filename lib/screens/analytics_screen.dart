import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../providers/transaction_provider.dart';
import '../widgets/empty_state.dart';
import '../providers/budget_provider.dart';
import '../providers/settings_provider.dart';
import '../services/report_service.dart';
import 'ai_insights_screen.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  bool get _isCurrentMonth {
    final n = DateTime.now();
    return _month.year == n.year && _month.month == n.month;
  }

  void _shift(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final totals = tx.categoryTotals(_month);
    final total = totals.values.fold(0, (a, b) => a + b);
    final prevMonth = DateTime(_month.year, _month.month - 1);
    final prevTotal = tx.monthExpense(prevMonth);
    final sorted = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: 'Monthly PDF report',
            onPressed: tx.inMonth(_month).isEmpty
                ? null
                : () => ReportService.shareMonthlyPdf(
                      month: _month,
                      tx: tx,
                      budgets: context.read<BudgetProvider>(),
                      name: context.read<SettingsProvider>().name,
                    ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 90),
        children: [
          // Month selector
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Previous month',
                onPressed: () => _shift(-1),
              ),
              Text(monthLabel(_month),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Next month',
                onPressed: _isCurrentMonth ? null : () => _shift(1),
              ),
            ],
          ),
          if (total == 0)
            const SizedBox(
              height: 400,
              child: EmptyState(
                icon: Icons.pie_chart_outline,
                message: 'No expenses in this month yet.',
              ),
            )
          else ...[
            // Summary
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Total spent'),
                    Text(formatMoney(total),
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: AppColors.expense)),
                    const SizedBox(height: 6),
                    _ChangeText(current: total, previous: prevTotal, prevLabel: monthLabel(prevMonth)),
                    const SizedBox(height: 6),
                    Text(
                      'Top category: ${sorted.first.key} '
                      '(${(sorted.first.value / total * 100).round()}% of spending)',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Pie chart
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Spending by category',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 200,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          PieChart(
                            PieChartData(
                              sectionsSpace: 2,
                              centerSpaceRadius: 50,
                              sections: sorted.map((e) {
                                final pct = e.value / total * 100;
                                return PieChartSectionData(
                                  value: e.value.toDouble(),
                                  color: categoryInfo(e.key).color,
                                  radius: 50,
                                  title: pct >= 6 ? '${pct.round()}%' : '',
                                  titleStyle: const TextStyle(
                                      color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                                );
                              }).toList(),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Spent', style: TextStyle(fontSize: 12)),
                              Text(formatMoney(total),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Legend
                    for (final e in sorted)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                  color: categoryInfo(e.key).color, shape: BoxShape.circle),
                            ),
                            const SizedBox(width: 8),
                            Icon(categoryInfo(e.key).icon, size: 18, color: categoryInfo(e.key).color),
                            const SizedBox(width: 6),
                            Expanded(child: Text(e.key)),
                            Text(formatMoney(e.value),
                                style: const TextStyle(fontWeight: FontWeight.w600)),
                            SizedBox(
                              width: 48,
                              child: Text('${(e.value / total * 100).round()}%',
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(fontSize: 12)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Bar chart
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Spending per day',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    SizedBox(height: 180, child: _DailyBarChart(month: _month, daily: tx.dailyTotals(_month))),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const AiInsightsScreen())),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Get AI insights'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChangeText extends StatelessWidget {
  final int current;
  final int previous;
  final String prevLabel;
  const _ChangeText({required this.current, required this.previous, required this.prevLabel});

  @override
  Widget build(BuildContext context) {
    if (previous == 0) {
      return Text('No spending recorded in $prevLabel',
          style: const TextStyle(fontSize: 12));
    }
    final change = (current - previous) / previous * 100;
    final up = change >= 0;
    final color = up ? AppColors.expense : AppColors.income;
    return Row(
      children: [
        Icon(up ? Icons.trending_up : Icons.trending_down, color: color, size: 18),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            '${change.abs().round()}% ${up ? 'more' : 'less'} than $prevLabel',
            style: TextStyle(color: color, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class _DailyBarChart extends StatelessWidget {
  final DateTime month;
  final Map<int, int> daily;
  const _DailyBarChart({required this.month, required this.daily});

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final maxValue = daily.values.isEmpty ? 0 : daily.values.reduce((a, b) => a > b ? a : b);

    return BarChart(
      BarChartData(
        maxY: maxValue == 0 ? 1 : maxValue * 1.2,
        gridData: FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (value, meta) {
                final d = value.toInt();
                if (d == 1 || d % 5 == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('$d', style: const TextStyle(fontSize: 10)),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
              'Day ${group.x}\n${formatMoney(rod.toY.toInt())}',
              const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
        barGroups: [
          for (var d = 1; d <= daysInMonth; d++)
            BarChartGroupData(
              x: d,
              barRods: [
                BarChartRodData(
                  toY: (daily[d] ?? 0).toDouble(),
                  color: AppColors.primary,
                  width: 6,
                  borderRadius: BorderRadius.circular(2),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
