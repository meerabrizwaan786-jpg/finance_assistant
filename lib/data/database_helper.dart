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
      version: 1,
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
      },
    );
  }
}
