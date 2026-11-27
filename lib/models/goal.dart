class Goal {
  final int? id;
  final String name;
  final int target;
  final int saved;
  final DateTime created;

  const Goal({
    this.id,
    required this.name,
    required this.target,
    this.saved = 0,
    required this.created,
  });

  double get progress => target == 0 ? 0 : (saved / target).clamp(0, 1).toDouble();
  bool get reached => saved >= target;
  int get remaining => target - saved < 0 ? 0 : target - saved;

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'target': target,
        'saved': saved,
        'created': created.toIso8601String(),
      };

  factory Goal.fromMap(Map<String, dynamic> m) => Goal(
        id: m['id'] as int?,
        name: m['name'] as String,
        target: (m['target'] as num).toInt(),
        saved: (m['saved'] as num).toInt(),
        created: DateTime.parse(m['created'] as String),
      );
}
