import 'package:flutter/material.dart';
import '../core/strings.dart';
import '../core/validators.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../providers/settings_provider.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _start() {
    final error = validateName(_ctrl.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final name = cleanName(_ctrl.text);
    context.read<SettingsProvider>().setName(name);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [AppColors.primary, AppColors.dark],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 44,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.trending_up, color: AppColors.primary, size: 44),
                  ),
                  SizedBox(height: 20),
                  Text(tr('Finance Assistant'),
                      style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  Text(
                    tr('Track spending, stay on budget and get smart AI advice.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 15),
                  ),
                  SizedBox(height: 28),
                  _Feature(icon: Icons.receipt_long, text: tr('Record income and expenses in seconds')),
                  _Feature(icon: Icons.pie_chart, text: tr('See where your money goes')),
                  _Feature(icon: Icons.savings, text: tr('Set budgets and get alerts')),
                  _Feature(icon: Icons.auto_awesome, text: tr('Get personal AI spending insights')),
                  SizedBox(height: 28),
                  Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        children: [
                          TextField(
                            controller: _ctrl,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _start(),
                            decoration: InputDecoration(
                              labelText: tr('What should we call you?'),
                              prefixIcon: Icon(Icons.person_outline),
                              errorText: _error,
                            ),
                          ),
                          SizedBox(height: 12),
                          FilledButton(
                            onPressed: _start,
                            style: FilledButton.styleFrom(minimumSize: Size.fromHeight(50)),
                            child: Text(tr('Get started')),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline, size: 14, color: Colors.white70),
                      SizedBox(width: 4),
                      Text(tr('Your data is saved securely in the cloud.'),
                          style: TextStyle(color: Colors.white70, fontSize: 12)),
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

class _Feature extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Feature({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: Colors.white24,
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(color: Colors.white, fontSize: 15))),
        ],
      ),
    );
  }
}
