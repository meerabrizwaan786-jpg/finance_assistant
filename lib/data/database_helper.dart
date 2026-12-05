import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._();
  static final DatabaseHelper instance = DatabaseHelper._();

  Database? _db;

  /// Deletes every row in every table (used when resetting the app).
  Future<void> wipeAll() async {
    final db = await database;
    for (final table in ['transactions', 'budgets', 'recurring', 'goals']) {
      await db.delete(table);
    }
  }

  Future<Database> get database async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'finance.db');
    return openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE transactions ('
          'id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'type TEXT NOT NULL, '
          'amount INTEGER NOT NULL, '
          'category TEXT NOT NULL, '
          'date TEXT NOT NULL, '
          'note TEXT)',
        );
        await db.execute(
          'CREATE TABLE budgets ('
          'category TEXT PRIMARY KEY, '
          'monthly_limit INTEGER NOT NULL)',
        );
        await _createVersion2Tables(db);
      },
      // Existing users (version 1) get the new tables without losing data
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _createVersion2Tables(db);
      },
    );
  }

  static Future<void> _createVersion2Tables(Database db) async {
    await db.execute(
      'CREATE TABLE recurring ('
      'id INTEGER PRIMARY KEY AUTOINCREMENT, '
      'type TEXT NOT NULL, '
      'amount INTEGER NOT NULL, '
      'category TEXT NOT NULL, '
      'note TEXT, '
      'day_of_month INTEGER NOT NULL, '
      'last_added TEXT)', // e.g. '2026-11'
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
}
