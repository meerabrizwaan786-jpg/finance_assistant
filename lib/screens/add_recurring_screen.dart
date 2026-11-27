import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../models/recurring.dart';
import '../providers/recurring_provider.dart';
import '../providers/transaction_provider.dart';

class AddRecurringScreen extends StatefulWidget {
  const AddRecurringScreen({super.key});

  @override
  State<AddRecurringScreen> createState() => _AddRecurringScreenState();
}

class _AddRecurringScreenState extends State<AddRecurringScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  String _type = 'expense';
  String? _category;
  int _day = 1;
  bool _showCategoryError = false;
  bool _saving = false;

  List<CategoryInfo> get _categories =>
      _type == 'expense' ? expenseCategories : incomeCategories;

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final formOk = _formKey.currentState!.validate();
    setState(() => _showCategoryError = _category == null);
    if (!formOk || _category == null) return;
    setState(() => _saving = true);

    final recurring = context.read<RecurringProvider>();
    final tx = context.read<TransactionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);

    final note = _noteCtrl.text.trim();
    await recurring.add(RecurringRule(
      type: _type,
      amount: int.parse(_amountCtrl.text),
      category: _category!,
      note: note.isEmpty ? null : note,
      dayOfMonth: _day,
    ));
    final added = await recurring.applyDue();
    if (added > 0) await tx.load();

    messenger.showSnackBar(SnackBar(
      content: Text(added > 0
          ? tr('Saved and added for this month')
          : tr('Saved. It will be added on day {0} of each month', [_day])),
    ));
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Add recurring'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'expense', label: Text(tr('Expense')), icon: Icon(Icons.remove_circle_outline)),
                ButtonSegment(value: 'income', label: Text(tr('Income')), icon: Icon(Icons.add_circle_outline)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _category = null;
              }),
            ),
            SizedBox(height: 20),
            TextFormField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(9),
              ],
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: _type == 'expense' ? AppColors.expense : AppColors.income,
              ),
              decoration: InputDecoration(labelText: tr('Amount every month'), prefixText: 'Rs. '),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                if (n == null || n <= 0) return tr('Enter an amount greater than 0');
                return null;
              },
            ),
            SizedBox(height: 20),
            Text(tr('Category'), style: Theme.of(context).textTheme.titleSmall),
            SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categories.map((c) {
                final selected = _category == c.name;
                return ChoiceChip(
                  avatar: Icon(c.icon, size: 18, color: selected ? Colors.white : c.color),
                  label: Text(trCat(c.name)),
                  selected: selected,
                  showCheckmark: false,
                  selectedColor: c.color,
                  labelStyle: TextStyle(color: selected ? Colors.white : null),
                  onSelected: (_) => setState(() {
                    _category = c.name;
                    _showCategoryError = false;
                  }),
                );
              }).toList(),
            ),
            if (_showCategoryError)
              Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(tr('Please choose a category'),
                    style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
              ),
            SizedBox(height: 20),
            DropdownButtonFormField<int>(
              value: _day,
              decoration: InputDecoration(labelText: tr('Day of the month')),
              items: [
                for (var d = 1; d <= 28; d++)
                  DropdownMenuItem(value: d, child: Text(tr('Day {0}', [d]))),
              ],
              onChanged: (v) => setState(() => _day = v ?? 1),
            ),
            SizedBox(height: 16),
            TextFormField(
              controller: _noteCtrl,
              maxLength: 60,
              decoration: InputDecoration(labelText: tr('Name (for example "Hostel rent")')),
            ),
            SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
              icon: Icon(Icons.check),
              label: Text(tr('Save')),
            ),
          ],
        ),
      ),
    );
  }
}
