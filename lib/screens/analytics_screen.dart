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
import '../services/report_service.dart';
import '../widgets/app_drawer.dart';
import '../widgets/month_calendar.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  int? _selectedDay;

  bool get _isCurrentMonth {
    final n = DateTime.now();
    return _month.year == n.year && _month.month == n.month;
  }

  void _shift(int delta) => setState(() {
        _month = DateTime(_month.year, _month.month + delta);
        _selectedDay = null;
      });

  Widget _statCard(String label, int amount, List<Color> colors, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(tr(label),
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(formatMoney(amount),
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final totals = tx.categoryTotals(_month);
    final total = totals.values.fold(0, (a, b) => a + b);
    final income = tx.monthIncome(_month);
    final prevMonth = DateTime(_month.year, _month.month - 1);
    final prevTotal = tx.monthExpense(prevMonth);
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final daily = tx.dailyTotals(_month);
    final day = _selectedDay ?? (_isCurrentMonth ? DateTime.now().day : null);

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: Text(tr('Analytics')),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: tr('Monthly PDF report'),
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
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        children: [
          // Calendar card with month selector
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(monthLabel(_month),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        tooltip: tr('Previous month'),
                        onPressed: () => _shift(-1),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        tooltip: tr('Next month'),
                        onPressed: _isCurrentMonth ? null : () => _shift(1),
                      ),
                    ],
                  ),
                  MonthCalendar(
                    month: _month,
                    daily: daily,
                    selectedDay: day,
                    onSelect: (d) => setState(() => _selectedDay = d),
                  ),
                  if (day != null) ...[
                    const Divider(),
                    Text(
                      (daily[day] ?? 0) > 0
                          ? tr('{0}: spent {1}', [formatDate(DateTime(_month.year, _month.month, day)), formatMoney(daily[day]!)])
                          : tr('{0}: no spending', [formatDate(DateTime(_month.year, _month.month, day))]),
                      style: TextStyle(fontWeight: FontWeight.w600, color: context.strongText),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Income and expense cards
          Row(
            children: [
              _statCard('Total income', income, const [AppColors.primary, Color(0xFF8E63F5)], Icons.account_balance_wallet_outlined),
              const SizedBox(width: 12),
              _statCard('Total expense', total, const [AppColors.accent, Color(0xFFFF9F68)], Icons.shopping_bag_outlined),
            ],
          ),
          const SizedBox(height: 12),

          if (total == 0)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Icon(Icons.pie_chart_outline, size: 56, color: AppColors.primary.withValues(alpha: 0.4)),
                    const SizedBox(height: 8),
                    Text(tr('No expenses in this month yet.'), textAlign: TextAlign.center),
                  ],
                ),
              ),
            )
          else ...[
            // Donut chart with legend
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Spending breakdown'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 6),
                    _ChangeText(current: total, previous: prevTotal, prevLabel: monthLabel(prevMonth)),
                    const SizedBox(height: 4),
                    Text(
                      tr('Top category: {0} ({1}% of spending)',
                          [trCat(sorted.first.key), (sorted.first.value / total * 100).round()]),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 210,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          PieChart(
                            PieChartData(
                              sectionsSpace: 3,
                              centerSpaceRadius: 58,
                              sections: sorted.map((e) {
                                final pct = e.value / total * 100;
                                return PieChartSectionData(
                                  value: e.value.toDouble(),
                                  color: categoryInfo(e.key).color,
                                  radius: 34,
                                  title: pct >= 7 ? '${pct.round()}%' : '',
                                  titleStyle: const TextStyle(
                                      color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                );
                              }).toList(),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(tr('Spent'), style: const TextStyle(fontSize: 12)),
                              Text(formatMoney(total),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in sorted)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: categoryInfo(e.key).color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(categoryInfo(e.key).icon, size: 16, color: categoryInfo(e.key).color),
                                const SizedBox(width: 6),
                                Text('${trCat(e.key)}  ${(e.value / total * 100).round()}%',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: categoryInfo(e.key).color)),
                              ],
                            ),
                          ),
                      ],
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
                    Text(tr('Spending per day'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 16),
                    SizedBox(height: 180, child: _DailyBarChart(month: _month, daily: daily)),
                  ],
                ),
              ),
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
      return Text(tr('No spending recorded in {0}', [prevLabel]), style: const TextStyle(fontSize: 12));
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
            up
                ? tr('{0}% more than {1}', [change.abs().round(), prevLabel])
                : tr('{0}% less than {1}', [change.abs().round(), prevLabel]),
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
              '${tr('Day {0}', [group.x])}\n${formatMoney(rod.toY.toInt())}',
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
                  gradient: const LinearGradient(
                    colors: [AppColors.primary, AppColors.blue],
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                  ),
                  width: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
