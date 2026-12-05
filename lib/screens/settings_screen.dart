import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme.dart';
import '../core/demo_data.dart';
import '../providers/settings_provider.dart';
import '../core/validators.dart';
import '../providers/budget_provider.dart';
import '../providers/goals_provider.dart';
import '../providers/insights_provider.dart';
import '../providers/recurring_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/ai_service.dart';
import 'auth_screens.dart';
import 'goals_screen.dart';
import 'pin_screen.dart';
import '../services/biometric_service.dart';
import 'recurring_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _editName(BuildContext context) async {
    final settings = context.read<SettingsProvider>();
    final ctrl = TextEditingController(text: settings.name ?? '');
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Your name')),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: validateName,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(c, true);
            },
            child: Text(tr('Save')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await settings.setName(cleanName(ctrl.text));
    }
  }

  Future<void> _editRecovery(BuildContext context) async {
    final settings = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final answer = TextEditingController();
    var question = recoveryQuestions.first;
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setDialog) => AlertDialog(
          title: Text(tr('Recovery question')),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: RecoveryQuestionFields(
                question: question,
                onQuestionChanged: (q) => setDialog(() => question = q),
                answer: answer,
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) Navigator.pop(c, true);
              },
              child: Text(tr('Save')),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await settings.setRecovery(question, answer.text);
      messenger.showSnackBar(SnackBar(content: Text(tr('Recovery question saved'))));
    }
  }

  Future<void> _testAi(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(tr('Testing the AI connection...'))));
    final result = await AiService().testConnection();
    messenger.hideCurrentSnackBar();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(result == null ? Icons.check_circle : Icons.error_outline,
            color: result == null ? AppColors.income : AppColors.expense, size: 40),
        title: Text(result == null ? tr('AI is working') : tr('AI is not working')),
        content: Text(result == null ? tr('The app connected to the Claude API successfully.') : tr(result)),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('OK')))],
      ),
    );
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
        content: Text(turnOn ? tr('App lock turned on') : tr('App lock turned off')),
      ));
    }
  }

  Future<void> _changePassword(BuildContext context) async {
    final settings = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final current = TextEditingController();
    final next = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Change password')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: current, obscureText: true, decoration: InputDecoration(labelText: tr('Current password'))),
            SizedBox(height: 12),
            TextField(controller: next, obscureText: true, decoration: InputDecoration(labelText: tr('New password'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Save'))),
        ],
      ),
    );
    if (ok != true) return;
    if (next.text.length < 6) {
      messenger.showSnackBar(SnackBar(content: Text(tr('Password must be at least 6 characters'))));
      return;
    }
    final changed = await settings.changePassword(current.text, next.text);
    messenger.showSnackBar(SnackBar(
      content: Text(changed ? tr('Password changed') : tr('Current password is wrong')),
    ));
  }

  Future<void> _toggleBiometric(BuildContext context, bool turnOn) async {
    final settings = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (!turnOn) {
      await settings.setBiometric(false);
      return;
    }
    if (!await BiometricService.available()) {
      messenger.showSnackBar(SnackBar(
        content: Text(tr('Fingerprint is not available. Add a fingerprint in the phone settings first.')),
      ));
      return;
    }
    final ok = await BiometricService.authenticate(tr('Confirm your fingerprint'));
    if (ok) {
      await settings.setBiometric(true);
      messenger.showSnackBar(SnackBar(content: Text(tr('Fingerprint unlock turned on'))));
    }
  }

  Future<bool> _confirm(BuildContext context, String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(title)),
        content: Text(tr(body)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr(action))),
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
    messenger.showSnackBar(SnackBar(content: Text(tr('Demo data added'))));
  }

  Future<void> _clearAll(BuildContext context) async {
    final tx = context.read<TransactionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await _confirm(context, 'Delete all transactions?', 'This cannot be undone.', 'Delete all')) return;
    await tx.clearAll();
    messenger.showSnackBar(SnackBar(content: Text(tr('All transactions deleted'))));
  }

  Future<void> _resetAlerts(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith('alert_')).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
    messenger.showSnackBar(SnackBar(content: Text(tr('Budget alerts will show again'))));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(tr('Settings'))),
      body: ListView(
        children: [
          _Header('Profile'),
          ListTile(
            leading: Icon(Icons.person_outline),
            title: Text(tr('Name')),
            subtitle: Text(settings.name ?? ''),
            trailing: Icon(Icons.edit),
            onTap: () => _editName(context),
          ),
          ListTile(
            leading: Icon(Icons.email_outlined),
            title: Text(tr('Email')),
            subtitle: Text(settings.email ?? ''),
          ),
          ListTile(
            leading: Icon(Icons.password),
            title: Text(tr('Change password')),
            trailing: Icon(Icons.chevron_right),
            onTap: () => _changePassword(context),
          ),
          ListTile(
            leading: Icon(Icons.help_outline),
            title: Text(tr('Recovery question')),
            subtitle: Text(settings.needsRecovery ? tr('Not set yet') : tr('Set')),
            trailing: Icon(Icons.chevron_right),
            onTap: () => _editRecovery(context),
          ),
          ListTile(
            leading: Icon(Icons.logout, color: AppColors.expense),
            title: Text(tr('Log out'), style: TextStyle(color: AppColors.expense)),
            onTap: () => confirmLogout(context),
          ),
          _Header('Appearance'),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(value: ThemeMode.system, label: Text(tr('System')), icon: Icon(Icons.brightness_auto)),
                ButtonSegment(value: ThemeMode.light, label: Text(tr('Light')), icon: Icon(Icons.light_mode)),
                ButtonSegment(value: ThemeMode.dark, label: Text(tr('Dark')), icon: Icon(Icons.dark_mode)),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (s) => settings.setThemeMode(s.first),
            ),
          ),
          _Header('Language'),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'ur', label: Text('اردو')),
              ],
              selected: {settings.language},
              onSelectionChanged: (s) => settings.setLanguage(s.first),
            ),
          ),
          _Header('Planning'),
          ListTile(
            leading: Icon(Icons.autorenew),
            title: Text(tr('Recurring transactions')),
            subtitle: Text(tr('Rent, fees, salary or subscriptions added every month')),
            trailing: Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecurringScreen())),
          ),
          ListTile(
            leading: Icon(Icons.flag_outlined),
            title: Text(tr('Savings goals')),
            subtitle: Text(tr('Save towards things you want')),
            trailing: Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => GoalsScreen())),
          ),
          _Header('Security'),
          SwitchListTile(
            secondary: Icon(Icons.pin_outlined),
            title: Text(tr('App lock (PIN)')),
            subtitle: Text(tr('Ask for a 4-digit PIN when the app opens')),
            value: settings.pinEnabled,
            onChanged: (v) => _togglePin(context, v),
          ),
          if (settings.pinEnabled)
            SwitchListTile(
              secondary: Icon(Icons.fingerprint),
              title: Text(tr('Unlock with fingerprint')),
              subtitle: Text(tr('Use your fingerprint instead of typing the PIN')),
              value: settings.biometric,
              onChanged: (v) => _toggleBiometric(context, v),
            ),
          _Header('Data'),
          ListTile(
            leading: Icon(Icons.wifi_tethering),
            title: Text(tr('Test AI connection')),
            subtitle: Text(tr('Checks the API key and internet connection')),
            onTap: () => _testAi(context),
          ),
          ListTile(
            leading: Icon(Icons.dataset_outlined),
            title: Text(tr('Load demo data')),
            subtitle: Text(tr('Adds sample transactions for 2 months')),
            onTap: () => _loadDemo(context),
          ),
          ListTile(
            leading: Icon(Icons.notifications_active_outlined),
            title: Text(tr('Reset budget alerts')),
            subtitle: Text(tr('Show 80% and 100% alerts again this month')),
            onTap: () => _resetAlerts(context),
          ),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: AppColors.expense),
            title: Text(tr('Clear all transactions'), style: TextStyle(color: AppColors.expense)),
            onTap: () => _clearAll(context),
          ),
          _Header('Privacy'),
          ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text(tr('Your data stays on this device')),
            subtitle: Text(tr(
                'All transactions and budgets are stored locally in SQLite. '
                'When you ask for AI insights, only monthly totals by category are sent. '
                'Notes and single transactions never leave the phone. '
                'Your PIN is stored only as a secure hash.')),
          ),
          ListTile(
            leading: Icon(Icons.info_outline),
            title: Text(tr('Not financial advice')),
            subtitle: Text(tr('AI insights are general guidance for learning and budgeting.')),
          ),
          _Header('About'),
          ListTile(
            leading: Icon(Icons.trending_up),
            title: Text(tr('AI-Powered Personal Finance Assistant')),
            subtitle: Text(tr('Version 1.0.0\nBuilt with Flutter, SQLite, Provider and the Claude API')),
            isThreeLine: true,
          ),
          SizedBox(height: 24),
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
      padding: EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(tr(text).toUpperCase(),
          style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary, letterSpacing: 1)),
    );
  }
}

/// Asks for confirmation, closes open pages and logs out.
Future<void> confirmLogout(BuildContext context) async {
  final settings = context.read<SettingsProvider>();
  final tx = context.read<TransactionProvider>();
  final budgets = context.read<BudgetProvider>();
  final goals = context.read<GoalsProvider>();
  final recurring = context.read<RecurringProvider>();
  final insights = context.read<InsightsProvider>();
  final nav = Navigator.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(tr('Log out?')),
      content: Text(tr('You will need your email and password to log in again.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Log out'))),
      ],
    ),
  );
  if (ok != true) return;
  nav.popUntil((route) => route.isFirst);
  await settings.logout();
  // Remove this user's data from memory (the database keeps it for next login)
  tx.clear();
  budgets.clear();
  goals.clear();
  recurring.clear();
  insights.clear();
}
