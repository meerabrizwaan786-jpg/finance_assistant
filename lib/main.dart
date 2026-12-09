import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'core/app_theme.dart';
import 'firebase_options.dart';
import 'providers/budget_provider.dart';
import 'providers/goals_provider.dart';
import 'providers/insights_provider.dart';
import 'providers/recurring_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/transaction_provider.dart';
import 'screens/main_shell.dart';
import 'screens/pin_screen.dart';
import 'screens/auth_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    // The app still works without the key; AI screens explain what is missing
    debugPrint('Could not load .env: $e');
  }
  await initializeDateFormatting(); // month names in English and Urdu
  try {
    // Firebase Authentication (accounts) + Cloud Firestore (all data).
    // firebase_options.dart is created by "flutterfire configure".
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    SettingsProvider.firebaseReady = true;
  } catch (e) {
    // Without Firebase the login screen shows an error message
    debugPrint('Firebase could not start: $e');
  }
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ChangeNotifierProvider(create: (_) => InsightsProvider()),
        ChangeNotifierProvider(create: (_) => RecurringProvider()),
        ChangeNotifierProvider(create: (_) => GoalsProvider()),
      ],
      child: const FinanceApp(),
    ),
  );
}

class FinanceApp extends StatefulWidget {
  const FinanceApp({super.key});

  @override
  State<FinanceApp> createState() => _FinanceAppState();
}

class _FinanceAppState extends State<FinanceApp> with WidgetsBindingObserver {
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed && _pausedAt != null) {
      if (DateTime.now().difference(_pausedAt!).inSeconds >= 30) {
        context.read<SettingsProvider>().lock();
      }
      _pausedAt = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    Widget home;
    if (!settings.loaded) {
      home = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else if (!settings.hasAccount) {
      home = const SignupScreen();
    } else if (!settings.loggedIn) {
      home = const LoginScreen();
    } else {
      home = const MainShell();
    }
    return MaterialApp(
      // A new key rebuilds every screen when the language changes
      key: ValueKey(settings.language),
      title: 'Finance Assistant',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: settings.themeMode,
      home: home,
      // Urdu is written right to left; the lock screen covers everything
      builder: (context, child) => Directionality(
        textDirection: settings.isUrdu ? TextDirection.rtl : TextDirection.ltr,
        child: Stack(
          children: [
            child ?? const SizedBox(),
            if (settings.isLocked)
              const Positioned.fill(child: PinScreen(mode: PinMode.unlock)),
          ],
        ),
      ),
    );
  }
}
