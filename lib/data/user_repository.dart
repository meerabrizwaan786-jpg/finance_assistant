import 'database_helper.dart';

class UserAccount {
  final int id;
  final String name;
  final String email;
  final String passwordHash;
  final String salt;
  final String? question;
  final String? answerHash;

  const UserAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.passwordHash,
    required this.salt,
    this.question,
    this.answerHash,
  });

  bool get hasRecovery => question != null && answerHash != null;

  factory UserAccount.fromMap(Map<String, dynamic> m) => UserAccount(
        id: m['id'] as int,
        name: m['name'] as String,
        email: m['email'] as String,
        passwordHash: m['password_hash'] as String,
        salt: m['salt'] as String,
        question: m['question'] as String?,
        answerHash: m['answer_hash'] as String?,
      );
}

/// All SQL for user accounts.
class UserRepository {
  final _helper = DatabaseHelper.instance;

  Future<UserAccount?> findByEmail(String email) async {
    final db = await _helper.database;
    final rows = await db.query('users', where: 'email = ?', whereArgs: [email.trim().toLowerCase()], limit: 1);
    return rows.isEmpty ? null : UserAccount.fromMap(rows.first);
  }

  Future<UserAccount?> findById(int id) async {
    final db = await _helper.database;
    final rows = await db.query('users', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : UserAccount.fromMap(rows.first);
  }

  Future<int> count() async {
    final db = await _helper.database;
    final rows = await db.rawQuery('SELECT COUNT(*) AS c FROM users');
    return (rows.first['c'] as num).toInt();
  }

  Future<int> create({
    required String name,
    required String email,
    required String passwordHash,
    required String salt,
    String? question,
    String? answerHash,
  }) async {
    final db = await _helper.database;
    return db.insert('users', {
      'name': name.trim(),
      'email': email.trim().toLowerCase(),
      'password_hash': passwordHash,
      'salt': salt,
      'question': question,
      'answer_hash': answerHash,
      'created': DateTime.now().toIso8601String(),
    });
  }

  Future<void> updatePassword(int id, String passwordHash) async {
    final db = await _helper.database;
    await db.update('users', {'password_hash': passwordHash}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> updateName(int id, String name) async {
    final db = await _helper.database;
    await db.update('users', {'name': name.trim()}, where: 'id = ?', whereArgs: [id]);
  }

  Future<void> setRecovery(int id, String question, String answerHash) async {
    final db = await _helper.database;
    await db.update('users', {'question': question, 'answer_hash': answerHash},
        where: 'id = ?', whereArgs: [id]);
  }

  /// Gives data created before accounts existed (user_id 0) to this user.
  Future<void> claimUnownedData(int userId) async {
    final db = await _helper.database;
    for (final table in ['transactions', 'budgets', 'recurring', 'goals']) {
      await db.update(table, {'user_id': userId}, where: 'user_id = 0');
    }
  }
}
