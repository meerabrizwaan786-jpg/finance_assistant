import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/strings.dart';
import '../providers/budget_provider.dart';
import '../providers/goals_provider.dart';
import '../providers/insights_provider.dart';
import '../providers/recurring_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/ai_assistant_bubble.dart';
import 'add_edit_transaction_screen.dart';
import 'analytics_screen.dart';
import 'budget_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';

class MainShell extends StatefulWidget {
  /// Current tab; the bottom bar and the side menu both change it.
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
    // Load this user's data, then add any recurring transactions that are due
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadUserData());
  }

  void _onTabChanged() {
    if (mounted) setState(() => _index = MainShell.tab.value);
  }

  @override
  void dispose() {
    MainShell.tab.removeListener(_onTabChanged);
    super.dispose();
  }

  Future<void> _loadUserData() async {
    final tx = context.read<TransactionProvider>();
    final budgets = context.read<BudgetProvider>();
    final goals = context.read<GoalsProvider>();
    final recurring = context.read<RecurringProvider>();
    final insights = context.read<InsightsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Future.wait([tx.load(), budgets.load(), goals.load(), recurring.load(), insights.load()]);
      await _applyRecurring();
    } catch (e) {
      // Usually: Firestore rules not published, or no internet on the very first login
      debugPrint('Could not load data from Cloud Firestore: $e');
      messenger.showSnackBar(SnackBar(content: Text(tr('Could not load your data. Check your internet and try again.'))));
    }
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

  Widget _navItem(int i, IconData icon, String label) {
    final selected = _index == i;
    final color = selected ? AppColors.accent : Colors.white70;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => MainShell.tab.value = i,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 2),
            Text(tr(label),
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                )),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(index: _index, children: _screens),
          // Floating AI assistant, always visible on the main tabs
          Builder(
            builder: (ctx) => PositionedDirectional(
              end: 16,
              bottom: MediaQuery.of(ctx).padding.bottom + 16,
              child: const AiAssistantBubble(),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        tooltip: tr('Add transaction'),
        shape: const CircleBorder(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddEditTransactionScreen()),
        ),
        child: const Icon(Icons.add, size: 30),
      ),
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        color: context.navBarColor,
        height: 68,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _navItem(0, Icons.home_rounded, 'Home'),
            _navItem(1, Icons.receipt_long_rounded, 'History'),
            const SizedBox(width: 48), // space for the + button
            _navItem(2, Icons.bar_chart_rounded, 'Analytics'),
            _navItem(3, Icons.savings_rounded, 'Budget'),
          ],
        ),
      ),
    );
  }
}
