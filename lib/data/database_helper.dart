import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  Database? _db;

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'finance.db');
    return openDatabase(
      path,
      version: 3,
      // New install: create the final tables directly
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE users ('
          'id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'name TEXT NOT NULL, '
          'email TEXT NOT NULL UNIQUE, '
          'password_hash TEXT NOT NULL, '
          'salt TEXT NOT NULL, '
          'question TEXT, '
          'answer_hash TEXT, '
          'created TEXT NOT NULL)',
        );
        await db.execute(
          'CREATE TABLE transactions ('
          'id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'user_id INTEGER NOT NULL DEFAULT 0, '
          'type TEXT NOT NULL, '
          'amount INTEGER NOT NULL, '
          'category TEXT NOT NULL, '
          'date TEXT NOT NULL, '
          'note TEXT)',
        );
        await db.execute(
          'CREATE TABLE budgets ('
          'user_id INTEGER NOT NULL DEFAULT 0, '
          'category TEXT NOT NULL, '
          'monthly_limit INTEGER NOT NULL, '
          'PRIMARY KEY (user_id, category))',
        );
        await db.execute(
          'CREATE TABLE recurring ('
          'id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'user_id INTEGER NOT NULL DEFAULT 0, '
          'type TEXT NOT NULL, '
          'amount INTEGER NOT NULL, '
          'category TEXT NOT NULL, '
          'note TEXT, '
          'day_of_month INTEGER NOT NULL, '
          'last_added TEXT)',
        );
        await db.execute(
          'CREATE TABLE goals ('
          'id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'user_id INTEGER NOT NULL DEFAULT 0, '
          'name TEXT NOT NULL, '
          'target INTEGER NOT NULL, '
          'saved INTEGER NOT NULL DEFAULT 0, '
          'created TEXT NOT NULL)',
        );
      },
      // Existing install: upgrade step by step and KEEP all data
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _upgradeTo2(db);
        if (oldVersion < 3) await _upgradeTo3(db);
      },
    );
  }

  /// Version 2 added recurring transactions and savings goals.
  static Future<void> _upgradeTo2(Database db) async {
    await db.execute(
      'CREATE TABLE recurring ('
      'id INTEGER PRIMARY KEY AUTOINCREMENT, '
      'type TEXT NOT NULL, '
      'amount INTEGER NOT NULL, '
      'category TEXT NOT NULL, '
      'note TEXT, '
      'day_of_month INTEGER NOT NULL, '
      'last_added TEXT)',
    );
    await db.execute(
      'CREATE TABLE goals ('
      'id INTEGER PRIMARY KEY AUTOINCREMENT, '
      'name TEXT NOT NULL, '
      'target INTEGER NOT NULL, '
      'saved INTEGER NOT NULL DEFAULT 0, '
      'created TEXT NOT NULL)',
    );
  }

  /// Version 3 adds user accounts. Existing rows get user_id 0 and are
  /// given to the first account (or the migrated account) later, so no data is lost.
  static Future<void> _upgradeTo3(Database db) async {
    await db.execute(
      'CREATE TABLE users ('
      'id INTEGER PRIMARY KEY AUTOINCREMENT, '
      'name TEXT NOT NULL, '
      'email TEXT NOT NULL UNIQUE, '
      'password_hash TEXT NOT NULL, '
      'salt TEXT NOT NULL, '
      'question TEXT, '
      'answer_hash TEXT, '
      'created TEXT NOT NULL)',
    );
    await db.execute('ALTER TABLE transactions ADD COLUMN user_id INTEGER NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE recurring ADD COLUMN user_id INTEGER NOT NULL DEFAULT 0');
    await db.execute('ALTER TABLE goals ADD COLUMN user_id INTEGER NOT NULL DEFAULT 0');
    // budgets needs a new primary key (user + category), so copy it into a new table
    await db.execute(
      'CREATE TABLE budgets_new ('
      'user_id INTEGER NOT NULL DEFAULT 0, '
      'category TEXT NOT NULL, '
      'monthly_limit INTEGER NOT NULL, '
      'PRIMARY KEY (user_id, category))',
    );
    await db.execute(
      'INSERT INTO budgets_new (user_id, category, monthly_limit) '
      'SELECT 0, category, monthly_limit FROM budgets',
    );
    await db.execute('DROP TABLE budgets');
    await db.execute('ALTER TABLE budgets_new RENAME TO budgets');
  }
}
