import 'package:flutter/material.dart';
import '../core/strings.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../models/transaction.dart';

class TransactionTile extends StatelessWidget {
  final TransactionModel t;
  final VoidCallback? onTap;

  const TransactionTile({super.key, required this.t, this.onTap});

  @override
  Widget build(BuildContext context) {
    final info = categoryInfo(t.category);
    final hasNote = (t.note ?? '').isNotEmpty;
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: info.color.withValues(alpha: 0.15),
        child: Icon(info.icon, color: info.color),
      ),
      title: Text(hasNote ? t.note! : trCat(t.category),
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${trCat(t.category)} | ${formatDate(t.date)}'),
      trailing: Text(
        '${t.isIncome ? '+' : '-'} ${formatMoney(t.amount)}',
        style: TextStyle(
          color: t.isIncome ? AppColors.income : AppColors.expense,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
