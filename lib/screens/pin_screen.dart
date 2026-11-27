import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../providers/settings_provider.dart';
import '../services/biometric_service.dart';

enum PinMode { unlock, create, turnOff }

class PinScreen extends StatefulWidget {
  final PinMode mode;
  const PinScreen({super.key, required this.mode});

  @override
  State<PinScreen> createState() => _PinScreenState();
}

class _PinScreenState extends State<PinScreen> {
  String _entered = '';
  String? _first; // first entry when creating a PIN
  String? _error;

  @override
  void initState() {
    super.initState();
    // Ask for the fingerprint straight away when the app is locked
    if (widget.mode == PinMode.unlock) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && context.read<SettingsProvider>().biometric) _tryBiometric();
      });
    }
  }

  Future<void> _tryBiometric() async {
    final settings = context.read<SettingsProvider>();
    final ok = await BiometricService.authenticate(tr('Unlock Finance Assistant'));
    if (ok && mounted) settings.unlockWithBiometric();
  }

  String get _title {
    switch (widget.mode) {
      case PinMode.unlock:
        return tr('Enter your PIN');
      case PinMode.create:
        return _first == null ? tr('Create a 4-digit PIN') : tr('Confirm your PIN');
      case PinMode.turnOff:
        return tr('Enter PIN to turn off app lock');
    }
  }

  void _tap(String digit) {
    if (_entered.length >= 4) return;
    setState(() {
      _entered += digit;
      _error = null;
    });
    if (_entered.length == 4) _done();
  }

  void _backspace() {
    if (_entered.isEmpty) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  Future<void> _done() async {
    final settings = context.read<SettingsProvider>();
    final nav = Navigator.maybeOf(context); // null on the lock screen
    final pin = _entered;
    await Future.delayed(Duration(milliseconds: 150));
    if (!mounted) return;

    switch (widget.mode) {
      case PinMode.unlock:
        if (!settings.unlock(pin)) {
          setState(() {
            _entered = '';
            _error = tr('Wrong PIN, try again');
          });
        }
      case PinMode.create:
        if (_first == null) {
          setState(() {
            _first = pin;
            _entered = '';
          });
        } else if (_first == pin) {
          await settings.setPin(pin);
          nav?.pop(true);
        } else {
          setState(() {
            _first = null;
            _entered = '';
            _error = tr('PINs did not match. Start again.');
          });
        }
      case PinMode.turnOff:
        if (settings.checkPin(pin)) {
          await settings.removePin();
          nav?.pop(true);
        } else {
          setState(() {
            _entered = '';
            _error = tr('Wrong PIN');
          });
        }
    }
  }

  Widget _key(String label, {VoidCallback? onTap, IconData? icon}) {
    return SizedBox(
      width: 76,
      height: 76,
      child: Material(
        color: onTap == null ? Colors.transparent : Theme.of(context).colorScheme.surfaceContainerHighest,
        shape: CircleBorder(),
        child: InkWell(
          customBorder: CircleBorder(),
          onTap: onTap,
          child: Center(
            child: icon != null
                ? Icon(icon, color: context.strongText)
                : Text(label,
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.w600, color: context.strongText)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];
    return Scaffold(
      appBar: widget.mode == PinMode.unlock ? null : AppBar(),
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(height: 40),
            CircleAvatar(
              radius: 36,
              backgroundColor: AppColors.primary,
              child: Icon(Icons.lock_outline, color: Colors.white, size: 34),
            ),
            SizedBox(height: 20),
            Text(_title,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: context.strongText)),
            SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(4, (i) {
                final filled = i < _entered.length;
                return AnimatedContainer(
                  duration: Duration(milliseconds: 150),
                  margin: EdgeInsets.symmetric(horizontal: 10),
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? AppColors.primary : Colors.transparent,
                    border: Border.all(color: AppColors.primary, width: 2),
                  ),
                );
              }),
            ),
            SizedBox(height: 16),
            SizedBox(
              height: 22,
              child: _error == null
                  ? null
                  : Text(_error!, style: TextStyle(color: AppColors.expense)),
            ),
            Spacer(),
            for (final row in rows)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [for (final d in row) _key(d, onTap: () => _tap(d))],
                ),
              ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  (widget.mode == PinMode.unlock && context.watch<SettingsProvider>().biometric)
                      ? _key('', icon: Icons.fingerprint, onTap: _tryBiometric)
                      : _key(''),
                  _key('0', onTap: () => _tap('0')),
                  _key('', icon: Icons.backspace_outlined, onTap: _backspace),
                ],
              ),
            ),
            SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}
