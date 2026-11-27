import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'core/app_theme.dart';
import 'core/constants.dart';
import 'core/formatters.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: '.env');
  runApp(const FinanceApp());
}

class FinanceApp extends StatelessWidget {
  const FinanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    final keyLoaded = (dotenv.env['ANTHROPIC_API_KEY'] ?? '').isNotEmpty;
    return MaterialApp(
      title: 'Finance Assistant',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: Scaffold(
        appBar: AppBar(title: const Text('Setup test')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(formatMoney(45000),
                  style: const TextStyle(fontSize: 32, color: AppColors.primary)),
              Text(formatDate(DateTime.now())),
              const SizedBox(height: 12),
              Icon(categoryInfo('Food').icon,
                  color: categoryInfo('Food').color, size: 40),
              const SizedBox(height: 12),
              Text(keyLoaded ? 'API key loaded - OK' : 'API key NOT found'),
            ],
          ),
        ),
      ),
    );
  }
}
