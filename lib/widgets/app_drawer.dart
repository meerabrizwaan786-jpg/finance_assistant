import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/strings.dart';
import '../providers/settings_provider.dart';
import '../providers/transaction_provider.dart';
import '../screens/goals_screen.dart';
import '../screens/main_shell.dart';
import '../screens/recurring_screen.dart';
import '../screens/settings_screen.dart';

/// Side menu (opens with the menu button or by swiping from the edge).
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final tx = context.watch<TransactionProvider>();
    final currentTab = MainShell.tab.value;

    void goToTab(int i) {
      Navigator.pop(context); // close the drawer
      MainShell.tab.value = i;
    }

    void open(Widget page) {
      Navigator.pop(context);
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    }

    Widget tabItem(int i, IconData icon, String label) => ListTile(
          leading: Icon(icon),
          title: Text(tr(label)),
          selected: currentTab == i,
          selectedTileColor: context.softBg,
          onTap: () => goToTab(i),
        );

    Widget pageItem(IconData icon, String label, Widget page) => ListTile(
          leading: Icon(icon),
          title: Text(tr(label)),
          onTap: () => open(page),
        );

    return Drawer(
      child: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 24, 20, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.dark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white,
                  child: Icon(Icons.trending_up, color: AppColors.primary, size: 30),
                ),
                const SizedBox(height: 12),
                Text(settings.name ?? '',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(tr('Balance: {0}', [formatMoney(tx.balance)]),
                    style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          // Menu items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                tabItem(0, Icons.home_outlined, 'Home'),
                tabItem(1, Icons.receipt_long_outlined, 'History'),
                tabItem(2, Icons.pie_chart_outline, 'Analytics'),
                tabItem(3, Icons.savings_outlined, 'Budget'),
                const Divider(),
                pageItem(Icons.flag_outlined, 'Savings goals', const GoalsScreen()),
                pageItem(Icons.autorenew, 'Recurring transactions', const RecurringScreen()),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: Text(tr('Dark mode')),
                  value: settings.themeMode == ThemeMode.dark ||
                      (settings.themeMode == ThemeMode.system && context.isDark),
                  onChanged: (v) => settings.setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
                ),
                ListTile(
                  leading: const Icon(Icons.translate),
                  title: Text(settings.isUrdu ? 'English' : 'اردو'),
                  onTap: () {
                    Navigator.pop(context);
                    settings.setLanguage(settings.isUrdu ? 'en' : 'ur');
                  },
                ),
                pageItem(Icons.settings_outlined, 'Settings', const SettingsScreen()),
                ListTile(
                  leading: const Icon(Icons.logout, color: AppColors.expense),
                  title: Text(tr('Log out'), style: const TextStyle(color: AppColors.expense)),
                  onTap: () {
                    Navigator.pop(context);
                    confirmLogout(context);
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(tr('Finance Assistant') + '  v1.0.0',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ),
        ],
      ),
    );
  }
}
