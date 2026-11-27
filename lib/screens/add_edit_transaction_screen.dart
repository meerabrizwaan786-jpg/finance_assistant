import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../models/transaction.dart';
import '../providers/budget_provider.dart';
import '../providers/transaction_provider.dart';

class AddEditTransactionScreen extends StatefulWidget {
  final TransactionModel? existing; // null = add, not null = edit

  const AddEditTransactionScreen({super.key, this.existing});

  @override
  State<AddEditTransactionScreen> createState() =>
      _AddEditTransactionScreenState();
}

class _AddEditTransactionScreenState extends State<AddEditTransactionScreen> {
  static String? _lastExpenseCategory;
  static String? _lastIncomeCategory;

  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  String _type = 'expense';
  String? _category;
  DateTime _date = DateTime.now();
  bool _showCategoryError = false;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  List<CategoryInfo> get _categories =>
      _type == 'expense' ? expenseCategories : incomeCategories;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      _type = e.type;
      _amountCtrl.text = e.amount.toString();
      _noteCtrl.text = e.note ?? '';
      _category = e.category;
      _date = e.date;
    } else {
      _category = _lastExpenseCategory;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _changeType(String type) {
    setState(() {
      _type = type;
      _category = type == 'expense' ? _lastExpenseCategory : _lastIncomeCategory;
      _showCategoryError = false;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final formOk = _formKey.currentState!.validate();
    setState(() => _showCategoryError = _category == null);
    if (!formOk || _category == null) return;

    setState(() => _saving = true);
    final note = _noteCtrl.text.trim();
    final t = TransactionModel(
      id: widget.existing?.id,
      type: _type,
      amount: int.parse(_amountCtrl.text),
      category: _category!,
      date: _date,
      note: note.isEmpty ? null : note,
    );

    final provider = context.read<TransactionProvider>();
    final budgets = context.read<BudgetProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);

    if (_isEdit) {
      await provider.update(t);
    } else {
      await provider.add(t);
    }
    if (_type == 'expense') {
      _lastExpenseCategory = _category;
    } else {
      _lastIncomeCategory = _category;
    }

    // Budget alert check
    String message = _isEdit ? 'Transaction updated' : 'Transaction saved';
    Color? color;
    final now = DateTime.now();
    if (_type == 'expense' && _date.year == now.year && _date.month == now.month) {
      final spent = provider.categoryTotals(now)[_category!] ?? 0;
      final alert = await budgets.checkAlert(_category!, spent);
      if (alert != null) {
        message = alert.text;
        color = alert.over ? AppColors.expense : AppColors.warning;
      }
    }

    messenger.clearSnackBars();
    messenger.showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: color,
      duration: const Duration(seconds: 4),
    ));
    nav.pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    await context.read<TransactionProvider>().delete(widget.existing!);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final amountColor =
        _type == 'expense' ? AppColors.expense : AppColors.income;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Edit Transaction' : 'Add Transaction'),
        actions: [
          if (_isEdit)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Delete',
              onPressed: _delete,
            ),
        ],
      ),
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
              onSelectionChanged: (s) => _changeType(s.first),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _amountCtrl,
              autofocus: !_isEdit,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(9),
              ],
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: amountColor),
              decoration: const InputDecoration(labelText: 'Amount', prefixText: 'Rs. '),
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
            const SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: const Text('Date'),
              subtitle: Text(formatDate(_date)),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickDate,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _noteCtrl,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              icon: const Icon(Icons.check),
              label: Text(_isEdit ? 'Update' : 'Save'),
            ),
          ],
        ),
      ),
    );
  }
}
