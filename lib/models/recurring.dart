class RecurringRule {
  final int? id;
  final String type; // 'income' or 'expense'
  final int amount;
  final String category;
  final String? note;
  final int dayOfMonth; // 1 to 28
  final String? lastAdded; // month already added, e.g. '2026-11'

  const RecurringRule({
    this.id,
    required this.type,
    required this.amount,
    required this.category,
    this.note,
    required this.dayOfMonth,
    this.lastAdded,
  });

  bool get isIncome => type == 'income';

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type,
        'amount': amount,
        'category': category,
        'note': note,
        'day_of_month': dayOfMonth,
        'last_added': lastAdded,
      };

  factory RecurringRule.fromMap(Map<String, dynamic> m) => RecurringRule(
        id: m['id'] as int?,
        type: m['type'] as String,
        amount: (m['amount'] as num).toInt(),
        category: m['category'] as String,
        note: m['note'] as String?,
        dayOfMonth: (m['day_of_month'] as num).toInt(),
        lastAdded: m['last_added'] as String?,
      );
}
