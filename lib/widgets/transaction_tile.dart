import 'package:flutter/material.dart';
import '../core/strings.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../models/transaction.dart';

class TransactionTile extends StatelessWidget {
  final TransactionModel t;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const TransactionTile({super.key, required this.t, this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final info = categoryInfo(t.category);
    final hasNote = (t.note ?? '').isNotEmpty;
    return ListTile(
      onTap: onTap,
      onLongPress: onLongPress,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: info.color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(info.icon, color: Colors.white, size: 22),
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
