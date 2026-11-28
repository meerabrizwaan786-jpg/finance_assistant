import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:provider/provider.dart';
import '../providers/recurring_provider.dart';
import '../providers/transaction_provider.dart';
import 'add_edit_transaction_screen.dart';
import 'analytics_screen.dart';
import 'budget_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';

class MainShell extends StatefulWidget {
  /// Current tab; the side menu changes it.
  static final tab = ValueNotifier<int>(0);

  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const _screens = [
    HomeScreen(),
    HistoryScreen(),
    AnalyticsScreen(),
    BudgetScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _index = MainShell.tab.value;
    MainShell.tab.addListener(_onTabChanged);
    // Add any recurring transactions that are due this month
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyRecurring());
  }

  void _onTabChanged() {
    if (mounted) setState(() => _index = MainShell.tab.value);
  }

  @override
  void dispose() {
    MainShell.tab.removeListener(_onTabChanged);
    super.dispose();
  }

  Future<void> _applyRecurring() async {
    final recurring = context.read<RecurringProvider>();
    final tx = context.read<TransactionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final added = await recurring.applyDue();
    if (added > 0) {
      await tx.load();
      messenger.showSnackBar(SnackBar(
        content: Text(tr('Added {0} recurring transaction(s) for this month', [added])),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _screens),
      floatingActionButton: FloatingActionButton(
        tooltip: tr('Add transaction'),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => AddEditTransactionScreen()),
        ),
        child: Icon(Icons.add),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => MainShell.tab.value = i,
        destinations: [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: tr('Home')),
          NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: tr('History')),
          NavigationDestination(icon: Icon(Icons.pie_chart_outline), selectedIcon: Icon(Icons.pie_chart), label: tr('Analytics')),
          NavigationDestination(icon: Icon(Icons.savings_outlined), selectedIcon: Icon(Icons.savings), label: tr('Budget')),
        ],
      ),
    );
  }
}
