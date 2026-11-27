class Budget {
  final String category;
  final int monthlyLimit;

  const Budget({required this.category, required this.monthlyLimit});

  Map<String, dynamic> toMap() => {
        'category': category,
        'monthly_limit': monthlyLimit,
      };

  factory Budget.fromMap(Map<String, dynamic> m) => Budget(
        category: m['category'] as String,
        monthlyLimit: (m['monthly_limit'] as num).toInt(),
      );
}
