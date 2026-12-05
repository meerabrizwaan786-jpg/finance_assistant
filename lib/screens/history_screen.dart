import 'package:flutter/material.dart';
import '../core/strings.dart';
import '../widgets/app_drawer.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../models/transaction.dart';
import '../providers/transaction_provider.dart';
import '../services/export_service.dart';
import '../widgets/empty_state.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_screen.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  String _type = 'all'; // all, income, expense
  String? _category;
  final Set<int> _hidden = {}; // rows removed by swipe, until the list reloads

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(d.year, d.month, d.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return tr('Today');
    if (diff == 1) return tr('Yesterday');
    return formatDate(d);
  }

  List<TransactionModel> _filter(List<TransactionModel> all) {
    final q = _query.toLowerCase();
    return all.where((t) {
      if (t.id != null && _hidden.contains(t.id)) return false;
      if (_type != 'all' && t.type != _type) return false;
      if (_category != null && t.category != _category) return false;
      if (q.isNotEmpty &&
          !t.category.toLowerCase().contains(q) &&
          !(t.note ?? '').toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _delete(TransactionModel t) async {
    final provider = context.read<TransactionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _hidden.add(t.id!)); // hide at once so the swipe animation finishes cleanly
    final ok = await provider.delete(t); // removes the row from the database and reloads
    if (!mounted) return;
    setState(() => _hidden.remove(t.id)); // the reloaded list no longer has it
    messenger.clearSnackBars();
    if (!ok) {
      messenger.showSnackBar(SnackBar(content: Text(tr('Could not delete this transaction. Please try again.'))));
      return;
    }
    messenger.showSnackBar(SnackBar(
      content: Text(tr('Transaction deleted')),
      duration: const Duration(seconds: 4),
      action: SnackBarAction(
        label: tr('UNDO'),
        onPressed: () => provider.restore(t),
      ),
    ));
  }

  void _openEdit(TransactionModel t) => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => AddEditTransactionScreen(existing: t)),
      );

  /// Press and hold a transaction: Edit or Delete.
  void _showActions(TransactionModel t) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: Text(tr('Edit')),
              onTap: () {
                Navigator.pop(c);
                _openEdit(t);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.expense),
              title: Text(tr('Delete'), style: const TextStyle(color: AppColors.expense)),
              onTap: () {
                Navigator.pop(c);
                _delete(t);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _swipeBackground(AlignmentDirectional alignment) => Container(
        color: AppColors.expense,
        alignment: alignment,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.delete, color: Colors.white),
            const SizedBox(width: 6),
            Text(tr('Delete'), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ],
        ),
      );


  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final filtered = _filter(tx.items);

    // Group by day (list is already newest first)
    final groups = <String, List<TransactionModel>>{};
    for (final t in filtered) {
      groups.putIfAbsent(dbDate(t.date), () => []).add(t);
    }

    final allCategories = [...expenseCategories, ...incomeCategories];
    final filtersActive = _query.isNotEmpty || _type != 'all' || _category != null;

    return Scaffold(
      drawer: AppDrawer(),
      appBar: AppBar(
        title: Text(tr('History')),
        actions: [
          IconButton(
            icon: Icon(Icons.ios_share),
            tooltip: tr('Export CSV'),
            onPressed: filtered.isEmpty ? null : () => ExportService.shareCsv(filtered),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v.trim()),
              decoration: InputDecoration(
                hintText: tr('Search notes or categories'),
                prefixIcon: Icon(Icons.search),
                isDense: true,
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: Icon(Icons.clear),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
          // Type filter
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final option in ['all', 'income', 'expense'])
                  Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(tr(option[0].toUpperCase() + option.substring(1))),
                      selected: _type == option,
                      onSelected: (_) => setState(() {
                        _type = option;
                        _category = null;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          // Category filter
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: EdgeInsets.symmetric(horizontal: 16),
              children: allCategories
                  .where((c) =>
                      _type == 'all' ||
                      (_type == 'expense' ? expenseCategories.contains(c) : incomeCategories.contains(c)))
                  .map((c) => Padding(
                        padding: EdgeInsets.only(right: 8),
                        child: FilterChip(
                          avatar: Icon(c.icon, size: 16, color: c.color),
                          label: Text(trCat(c.name)),
                          selected: _category == c.name,
                          onSelected: (sel) => setState(() => _category = sel ? c.name : null),
                        ),
                      ))
                  .toList(),
            ),
          ),
          if (filtered.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Row(
                children: [
                  Icon(Icons.swipe, size: 14, color: Colors.grey.shade600),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(tr('Swipe a transaction or press and hold it to delete.'),
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ),
                ],
              ),
            ),
          Divider(height: 1),
          // List
          Expanded(
            child: filtered.isEmpty
                ? EmptyState(
                    icon: filtersActive ? Icons.search_off : Icons.receipt_long,
                    message: filtersActive
                        ? tr('No transactions match your search or filters.')
                        : tr('No transactions yet.\nTap + to add your first one.'),
                    buttonText: filtersActive ? tr('Clear filters') : null,
                    onPressed: filtersActive
                        ? () {
                            _searchCtrl.clear();
                            setState(() {
                              _query = '';
                              _type = 'all';
                              _category = null;
                            });
                          }
                        : null,
                  )
                : ListView(
                    padding: EdgeInsets.only(bottom: 100),
                    children: [
                      for (final entry in groups.entries)
                        Card(
                          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              _DayHeader(
                                label: _dayLabel(entry.value.first.date),
                                net: entry.value.fold(0, (s, t) => s + (t.isIncome ? t.amount : -t.amount)),
                              ),
                              for (final t in entry.value)
                                Dismissible(
                                  key: ValueKey('tx-${t.id}'),
                                  // Swipe either way (also works right-to-left in Urdu)
                                  direction: DismissDirection.horizontal,
                                  background: _swipeBackground(AlignmentDirectional.centerStart),
                                  secondaryBackground: _swipeBackground(AlignmentDirectional.centerEnd),
                                  onDismissed: (_) => _delete(t),
                                  child: TransactionTile(
                                    t: t,
                                    onTap: () => _openEdit(t),
                                    onLongPress: () => _showActions(t),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _DayHeader extends StatelessWidget {
  final String label;
  final int net;
  const _DayHeader({required this.label, required this.net});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          Text(label, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: context.strongText)),
          const Spacer(),
          Text(
            '${net >= 0 ? '+' : '-'} ${formatMoney(net.abs())}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: net >= 0 ? AppColors.income : AppColors.expense,
            ),
          ),
        ],
      ),
    );
  }
}
