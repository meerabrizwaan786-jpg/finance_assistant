import 'package:flutter/material.dart';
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
          ? 'Saved and added for this month'
          : 'Saved. It will be added on day $_day of each month'),
    ));
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Add recurring')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'expense', label: Text('Expense'), icon: Icon(Icons.remove_circle_outline)),
                ButtonSegment(value: 'income', label: Text('Income'), icon: Icon(Icons.add_circle_outline)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _category = null;
              }),
            ),
            const SizedBox(height: 20),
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
              decoration: const InputDecoration(labelText: 'Amount every month', prefixText: 'Rs. '),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                if (n == null || n <= 0) return 'Enter an amount greater than 0';
                return null;
              },
            ),
            const SizedBox(height: 20),
            Text('Category', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _categories.map((c) {
                final selected = _category == c.name;
                return ChoiceChip(
                  avatar: Icon(c.icon, size: 18, color: selected ? Colors.white : c.color),
                  label: Text(c.name),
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
                padding: const EdgeInsets.only(top: 6),
                child: Text('Please choose a category',
                    style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
              ),
            const SizedBox(height: 20),
            DropdownButtonFormField<int>(
              value: _day,
              decoration: const InputDecoration(labelText: 'Day of the month'),
              items: [
                for (var d = 1; d <= 28; d++)
                  DropdownMenuItem(value: d, child: Text('Day $d')),
              ],
              onChanged: (v) => setState(() => _day = v ?? 1),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _noteCtrl,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Name (for example "Hostel rent")'),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              icon: const Icon(Icons.check),
              label: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
