import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme.dart';
import '../core/demo_data.dart';
import '../providers/settings_provider.dart';
import '../providers/transaction_provider.dart';
import 'goals_screen.dart';
import 'pin_screen.dart';
import 'recurring_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _editName(BuildContext context) async {
    final settings = context.read<SettingsProvider>();
    final ctrl = TextEditingController(text: settings.name ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) {
      await settings.setName(ctrl.text);
    }
  }

  Future<void> _togglePin(BuildContext context, bool turnOn) async {
    final messenger = ScaffoldMessenger.of(context);
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PinScreen(mode: turnOn ? PinMode.create : PinMode.turnOff),
      ),
    );
    if (changed == true) {
      messenger.showSnackBar(SnackBar(
        content: Text(turnOn ? 'App lock turned on' : 'App lock turned off'),
      ));
    }
  }

  Future<bool> _confirm(BuildContext context, String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _loadDemo(BuildContext context) async {
    final tx = context.read<TransactionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    await insertDemoData();
    await tx.load();
    messenger.showSnackBar(const SnackBar(content: Text('Demo data added')));
  }

  Future<void> _clearAll(BuildContext context) async {
    final tx = context.read<TransactionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await _confirm(context, 'Delete all transactions?', 'This cannot be undone.', 'Delete all')) return;
    await tx.clearAll();
    messenger.showSnackBar(const SnackBar(content: Text('All transactions deleted')));
  }

  Future<void> _resetAlerts(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith('alert_')).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
    messenger.showSnackBar(const SnackBar(content: Text('Budget alerts will show again')));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        children: [
          const _Header('Profile'),
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('Name'),
            subtitle: Text(settings.name ?? ''),
            trailing: const Icon(Icons.edit),
            onTap: () => _editName(context),
          ),
          const _Header('Planning'),
          ListTile(
            leading: const Icon(Icons.autorenew),
            title: const Text('Recurring transactions'),
            subtitle: const Text('Rent, fees, salary or subscriptions added every month'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const RecurringScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.flag_outlined),
            title: const Text('Savings goals'),
            subtitle: const Text('Save towards things you want'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GoalsScreen())),
          ),
          const _Header('Security'),
          SwitchListTile(
            secondary: const Icon(Icons.pin_outlined),
            title: const Text('App lock (PIN)'),
            subtitle: const Text('Ask for a 4-digit PIN when the app opens'),
            value: settings.pinEnabled,
            onChanged: (v) => _togglePin(context, v),
          ),
          const _Header('Data'),
          ListTile(
            leading: const Icon(Icons.dataset_outlined),
            title: const Text('Load demo data'),
            subtitle: const Text('Adds sample transactions for 2 months'),
            onTap: () => _loadDemo(context),
          ),
          ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: const Text('Reset budget alerts'),
            subtitle: const Text('Show 80% and 100% alerts again this month'),
            onTap: () => _resetAlerts(context),
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever_outlined, color: AppColors.expense),
            title: const Text('Clear all transactions', style: TextStyle(color: AppColors.expense)),
            onTap: () => _clearAll(context),
          ),
          const _Header('Privacy'),
          const ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text('Your data stays on this device'),
            subtitle: Text(
                'All transactions and budgets are stored locally in SQLite. '
                'When you ask for AI insights, only monthly totals by category are sent. '
                'Notes and single transactions never leave the phone. '
                'Your PIN is stored only as a secure hash.'),
          ),
          const ListTile(
            leading: Icon(Icons.info_outline),
            title: Text('Not financial advice'),
            subtitle: Text('AI insights are general guidance for learning and budgeting.'),
          ),
          const _Header('About'),
          const ListTile(
            leading: Icon(Icons.trending_up),
            title: Text('AI-Powered Personal Finance Assistant'),
            subtitle: Text('Version 1.0.0\nBuilt with Flutter, SQLite, Provider and the Claude API'),
            isThreeLine: true,
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(text.toUpperCase(),
          style: const TextStyle(
              fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary, letterSpacing: 1)),
    );
  }
}
