import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/strings.dart';
import '../core/validators.dart';
import '../providers/settings_provider.dart';

/// Shared layout: header with the logo, form card below.
class _AuthLayout extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget form;
  final bool showBack;
  const _AuthLayout({required this.title, required this.subtitle, required this.form, this.showBack = false});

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
          child: Stack(
            children: [
              Center(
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
                      Card(child: Padding(padding: const EdgeInsets.all(20), child: form)),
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
              if (showBack)
                PositionedDirectional(
                  top: 4,
                  start: 4,
                  child: IconButton(
                    icon: const BackButtonIcon(),
                    color: Colors.white,
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
            ],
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

/// Dropdown + answer field for the recovery question (used at sign up and in Settings).
class RecoveryQuestionFields extends StatelessWidget {
  final String question;
  final ValueChanged<String> onQuestionChanged;
  final TextEditingController answer;
  const RecoveryQuestionFields({
    super.key,
    required this.question,
    required this.onQuestionChanged,
    required this.answer,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        DropdownButtonFormField<String>(
          value: question,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: tr('Recovery question'),
            prefixIcon: const Icon(Icons.help_outline),
          ),
          items: [
            for (final q in recoveryQuestions)
              DropdownMenuItem(value: q, child: Text(tr(q), overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) => onQuestionChanged(v ?? recoveryQuestions.first),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: answer,
          decoration: InputDecoration(
            labelText: tr('Your answer'),
            helperText: tr('Used to reset your password if you forget it'),
            prefixIcon: const Icon(Icons.key_outlined),
          ),
          validator: (v) => (v ?? '').trim().length < 2 ? tr('Please enter an answer') : null,
        ),
      ],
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
  final _answer = TextEditingController();
  String _question = recoveryQuestions.first;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Keep the name typed before accounts existed (only if it is a valid name)
    final old = context.read<SettingsProvider>().legacyName ?? '';
    _name = TextEditingController(text: validateName(old) == null ? old : '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _answer.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final nav = Navigator.of(context);
    final error = await context.read<SettingsProvider>().signUp(
          newName: cleanName(_name.text),
          newEmail: _email.text,
          password: _password.text,
          question: _question,
          answer: _answer.text,
        );
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _busy = false;
        _error = tr(error);
      });
      return;
    }
    // The app now shows the home screen; close this page if it was opened from Log in
    if (nav.canPop()) nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final hasAccount = context.watch<SettingsProvider>().hasAccount;
    return _AuthLayout(
      title: tr('Create your account'),
      subtitle: tr('Track spending, stay on budget and get smart AI advice.'),
      showBack: Navigator.of(context).canPop(),
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: tr('Full name'), prefixIcon: const Icon(Icons.person_outline)),
              validator: validateName,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(labelText: tr('Email'), prefixIcon: const Icon(Icons.email_outlined)),
              validator: validateEmail,
            ),
            const SizedBox(height: 12),
            _PasswordField(controller: _password, label: tr('Password'), validator: validatePassword),
            const SizedBox(height: 12),
            _PasswordField(
              controller: _confirm,
              label: tr('Confirm password'),
              validator: (v) => v != _password.text ? tr('Passwords do not match') : null,
            ),
            const SizedBox(height: 12),
            RecoveryQuestionFields(
              question: _question,
              onQuestionChanged: (q) => setState(() => _question = q),
              answer: _answer,
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.expense, fontWeight: FontWeight.w600)),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _submit,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: Text(tr('Create account')),
            ),
            if (hasAccount)
              TextButton(
                onPressed: () => Navigator.of(context).canPop()
                    ? Navigator.pop(context)
                    : Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen())),
                child: Text(tr('Already have an account? Log in')),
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
    _email = TextEditingController(text: context.read<SettingsProvider>().lastEmail ?? '');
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
    final messenger = ScaffoldMessenger.of(context);
    final email = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => ForgotPasswordScreen(initialEmail: _email.text)),
    );
    if (email != null && mounted) {
      _email.text = email;
      _password.clear();
      messenger.showSnackBar(SnackBar(content: Text(tr('Password updated. Please log in with your new password.'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthLayout(
      title: tr('Welcome back'),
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
              validator: validateEmail,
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
            TextButton(
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const SignupScreen())),
              child: Text(tr("Don't have an account? Sign up")),
            ),
          ],
        ),
      ),
    );
  }
}

// ======================= FORGOT PASSWORD =======================
/// Step 1: email. Step 2: answer the recovery question and choose a new password.
/// Only the password changes; the account and all its data stay the same.
class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email;
  final _answer = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String? _question; // set after the email is found
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _email.dispose();
    _answer.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _findAccount() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final q = await context.read<SettingsProvider>().recoveryQuestionFor(_email.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (q == null) {
        _error = tr('No account with this email on this phone.');
      } else if (q.isEmpty) {
        _error = tr('This account has no recovery question yet. Log in on this phone and set one in Settings.');
      } else {
        _error = null;
        _question = q;
      }
    });
  }

  Future<void> _reset() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final nav = Navigator.of(context);
    final ok = await context.read<SettingsProvider>().resetPassword(_email.text, _answer.text, _password.text);
    if (!mounted) return;
    if (ok) {
      nav.pop(_email.text.trim().toLowerCase());
    } else {
      setState(() {
        _busy = false;
        _error = tr('The answer is not correct.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final step2 = _question != null;
    return _AuthLayout(
      title: tr('Reset password'),
      subtitle: tr('Your account and all your data will be kept.'),
      showBack: true,
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _email,
              enabled: !step2,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: tr('Email'), prefixIcon: const Icon(Icons.email_outlined)),
              validator: validateEmail,
            ),
            if (step2) ...[
              const SizedBox(height: 16),
              Text(tr(_question!), style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              TextFormField(
                controller: _answer,
                decoration: InputDecoration(labelText: tr('Your answer'), prefixIcon: const Icon(Icons.key_outlined)),
                validator: (v) => (v ?? '').trim().isEmpty ? tr('Please enter an answer') : null,
              ),
              const SizedBox(height: 12),
              _PasswordField(controller: _password, label: tr('New password'), validator: validatePassword),
              const SizedBox(height: 12),
              _PasswordField(
                controller: _confirm,
                label: tr('Confirm password'),
                action: TextInputAction.done,
                onSubmit: _reset,
                validator: (v) => v != _password.text ? tr('Passwords do not match') : null,
              ),
            ],
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.expense, fontWeight: FontWeight.w600)),
              ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : (step2 ? _reset : _findAccount),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: Text(step2 ? tr('Save new password') : tr('Continue')),
            ),
          ],
        ),
      ),
    );
  }
}
