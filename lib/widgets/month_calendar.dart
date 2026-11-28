import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/app_theme.dart';
import '../core/strings.dart';

/// Month grid. Days with spending get an orange dot; tap a day to select it.
class MonthCalendar extends StatelessWidget {
  final DateTime month;
  final Map<int, int> daily; // day -> amount spent
  final int? selectedDay;
  final ValueChanged<int> onSelect;

  const MonthCalendar({
    super.key,
    required this.month,
    required this.daily,
    required this.selectedDay,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = DateTime(month.year, month.month, 1).weekday % 7; // Sunday first
    final now = DateTime.now();
    final locale = S.urdu ? 'ur' : 'en_US';
    // 1 January 2023 was a Sunday
    final weekdays = [
      for (var i = 0; i < 7; i++) DateFormat('EEEEE', locale).format(DateTime(2023, 1, 1 + i)),
    ];

    Widget dayCell(int d) {
      final date = DateTime(month.year, month.month, d);
      final selected = d == selectedDay;
      final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
      final future = date.isAfter(now);
      final spent = (daily[d] ?? 0) > 0;
      return InkWell(
        customBorder: const CircleBorder(),
        onTap: future ? null : () => onSelect(d),
        child: Container(
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? AppColors.primary : null,
            border: isToday && !selected ? Border.all(color: AppColors.primary, width: 1.5) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$d',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: selected ? Colors.white : (future ? Colors.grey : null),
                ),
              ),
              if (spent)
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? Colors.white : AppColors.accent,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (final w in weekdays)
              Expanded(
                child: Center(
                  child: Text(w,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < lead; i++) const SizedBox(),
            for (var d = 1; d <= days; d++) dayCell(d),
          ],
        ),
      ],
    );
  }
}
