import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/strings.dart';
import '../data/database_helper.dart';
import '../providers/budget_provider.dart';
import '../providers/goals_provider.dart';
import '../providers/recurring_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/transaction_provider.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? _validateEmail(String? v) {
  final value = (v ?? '').trim();
  if (value.isEmpty) return tr('Please enter your email');
  if (!_emailPattern.hasMatch(value)) return tr('Please enter a valid email');
  return null;
}

String? _validatePassword(String? v) {
  if ((v ?? '').length < 6) return tr('Password must be at least 6 characters');
  return null;
}

/// Shared layout: violet header with the logo, white form card below.
class _AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget form;
  const _AuthLayout({required this.title, required this.subtitle, required this.form});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary, AppColors.dark],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 40,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.trending_up, color: AppColors.primary, size: 40),
                  ),
                  const SizedBox(height: 16),
                  Text(title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 14)),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(padding: const EdgeInsets.all(20), child: form),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.lock_outline, size: 14, color: Colors.white70),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(tr('Your account is stored securely on this phone.'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Password field with a show/hide eye button.
class _PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final TextInputAction action;
  final VoidCallback? onSubmit;
  const _PasswordField({
    required this.controller,
    required this.label,
    this.validator,
    this.action = TextInputAction.next,
    this.onSubmit,
  });

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _hidden,
      textInputAction: widget.action,
      onFieldSubmitted: (_) => widget.onSubmit?.call(),
      validator: widget.validator,
      decoration: InputDecoration(
        labelText: widget.label,
        prefixIcon: const Icon(Icons.lock_outline),
        suffixIcon: IconButton(
          icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
          tooltip: _hidden ? tr('Show password') : tr('Hide password'),
          onPressed: () => setState(() => _hidden = !_hidden),
        ),
      ),
    );
  }
}

// ======================= SIGN UP =======================
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Keep the name of people who used the app before accounts existed
    _name = TextEditingController(text: context.read<SettingsProvider>().name ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    await context.read<SettingsProvider>().signUp(_name.text, _email.text, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    return _AuthLayout(
      title: tr('Create your account'),
      subtitle: tr('Track spending, stay on budget and get smart AI advice.'),
      form: Form(
        key: _formKey,
        child: Column(
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: tr('Full name'), prefixIcon: const Icon(Icons.person_outline)),
              validator: (v) => (v ?? '').trim().isEmpty ? tr('Please enter your name') : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: tr('Email'), prefixIcon: const Icon(Icons.email_outlined)),
              validator: _validateEmail,
            ),
            const SizedBox(height: 12),
            _PasswordField(controller: _password, label: tr('Password'), validator: _validatePassword),
            const SizedBox(height: 12),
            _PasswordField(
              controller: _confirm,
              label: tr('Confirm password'),
              action: TextInputAction.done,
              onSubmit: _submit,
              validator: (v) => v != _password.text ? tr('Passwords do not match') : null,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: Text(tr('Create account')),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================= LOG IN =======================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email;
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: context.read<SettingsProvider>().email ?? '');
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await context.read<SettingsProvider>().login(_email.text, _password.text);
    if (!ok && mounted) {
      setState(() {
        _busy = false;
        _error = tr('Wrong email or password');
      });
    }
  }

  Future<void> _forgotPassword() async {
    final settings = context.read<SettingsProvider>();
    final tx = context.read<TransactionProvider>();
    final budgets = context.read<BudgetProvider>();
    final goals = context.read<GoalsProvider>();
    final recurring = context.read<RecurringProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Forgot password?')),
        content: Text(tr(
            'For your privacy, the password is saved only on this phone and cannot be recovered. '
            'You can reset the app: this deletes your account and all data on this phone.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.expense),
            child: Text(tr('Reset app')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await DatabaseHelper.instance.wipeAll();
    await settings.resetEverything();
    await tx.load();
    await budgets.load();
    await goals.load();
    await recurring.load();
  }

  @override
  Widget build(BuildContext context) {
    final name = context.watch<SettingsProvider>().name ?? '';
    return _AuthLayout(
      title: tr('Welcome back, {0}', [name]),
      subtitle: tr('Log in to continue'),
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: tr('Email'), prefixIcon: const Icon(Icons.email_outlined)),
              validator: _validateEmail,
            ),
            const SizedBox(height: 12),
            _PasswordField(
              controller: _password,
              label: tr('Password'),
              action: TextInputAction.done,
              onSubmit: _submit,
              validator: (v) => (v ?? '').isEmpty ? tr('Please enter your password') : null,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.expense, fontWeight: FontWeight.w600)),
              ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(onPressed: _forgotPassword, child: Text(tr('Forgot password?'))),
            ),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: Text(tr('Log in')),
            ),
          ],
        ),
      ),
    );
  }
}
