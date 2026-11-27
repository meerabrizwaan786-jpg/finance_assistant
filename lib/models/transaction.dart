import '../core/formatters.dart';

class TransactionModel {
  final int? id;
  final String type; // 'income' or 'expense'
  final int amount; // whole rupees
  final String category;
  final DateTime date;
  final String? note;

  const TransactionModel({
    this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.date,
    this.note,
  });

  bool get isIncome => type == 'income';

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type,
        'amount': amount,
        'category': category,
        'date': dbDate(date),
        'note': note,
      };

  factory TransactionModel.fromMap(Map<String, dynamic> m) => TransactionModel(
        id: m['id'] as int?,
        type: m['type'] as String,
        amount: (m['amount'] as num).toInt(),
        category: m['category'] as String,
        date: DateTime.parse(m['date'] as String),
        note: m['note'] as String?,
      );

  TransactionModel copyWith({int? id}) => TransactionModel(
        id: id ?? this.id,
        type: type,
        amount: amount,
        category: category,
        date: date,
        note: note,
      );
}
