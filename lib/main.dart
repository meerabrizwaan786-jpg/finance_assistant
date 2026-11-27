import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'core/app_theme.dart';
import 'core/formatters.dart';
import 'data/transaction_repository.dart';
import 'models/transaction.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.lightTheme,
    home: const DbTestScreen(),
  ));
}

class DbTestScreen extends StatefulWidget {
  const DbTestScreen({super.key});
  @override
  State<DbTestScreen> createState() => _DbTestScreenState();
}

class _DbTestScreenState extends State<DbTestScreen> {
  final repo = TransactionRepository();
  List<TransactionModel> items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final all = await repo.getAll();
    setState(() => items = all);
  }

  Future<void> _addTest() async {
    await repo.insert(TransactionModel(
      type: 'expense',
      amount: 1200,
      category: 'Food',
      date: DateTime.now(),
      note: 'Test lunch',
    ));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Database test: ${items.length} rows')),
      body: ListView(
        children: items
            .map((t) => ListTile(
                  title: Text('${t.category} - ${formatMoney(t.amount)}'),
                  subtitle: Text(formatDate(t.date)),
                ))
            .toList(),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addTest,
        child: const Icon(Icons.add),
      ),
    );
  }
}
