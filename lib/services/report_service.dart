import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../core/formatters.dart';
import '../providers/budget_provider.dart';
import '../providers/transaction_provider.dart';

/// Creates a monthly PDF report and opens the share menu.
class ReportService {
  static final _teal = PdfColor.fromHex('#00796B');
  static final _light = PdfColor.fromHex('#E0F2F1');

  // The built-in PDF font only supports basic Latin characters
  static String _safe(String s) => s.replaceAll(RegExp(r'[^\x20-\x7E]'), '?');

  static pw.Widget _heading(String text) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 18, bottom: 6),
        child: pw.Text(text,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _teal)),
      );

  static pw.Widget _box(String label, String value) => pw.Expanded(
        child: pw.Container(
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: _light,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
              pw.SizedBox(height: 4),
              pw.Text(value, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            ],
          ),
        ),
      );

  static pw.Widget _table(List<String> headers, List<List<String>> rows, {Set<int> right = const {}}) {
    return pw.TableHelper.fromTextArray(
      headers: headers,
      data: rows,
      headerStyle: pw.TextStyle(color: PdfColors.white, fontWeight: pw.FontWeight.bold, fontSize: 10),
      headerDecoration: pw.BoxDecoration(color: _teal),
      cellStyle: const pw.TextStyle(fontSize: 9),
      cellAlignments: {for (final i in right) i: pw.Alignment.centerRight},
      border: pw.TableBorder.all(color: PdfColors.grey300, width: 0.5),
    );
  }

  static Future<void> shareMonthlyPdf({
    required DateTime month,
    required TransactionProvider tx,
    required BudgetProvider budgets,
    String? name,
  }) async {
    final items = tx.inMonth(month)..sort((a, b) => a.date.compareTo(b.date));
    final income = tx.monthIncome(month);
    final expense = tx.monthExpense(month);
    final saved = income - expense;
    final totals = tx.categoryTotals(month);
    final cats = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      build: (ctx) => [
        pw.Text('Monthly Finance Report',
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: _teal)),
        pw.Text(monthLabel(month, english: true) + (name == null || name.isEmpty ? '' : '  |  ${_safe(name)}'),
            style: const pw.TextStyle(fontSize: 12)),
        pw.SizedBox(height: 16),
        pw.Row(children: [
          _box('Income', formatMoney(income)),
          pw.SizedBox(width: 8),
          _box('Expenses', formatMoney(expense)),
          pw.SizedBox(width: 8),
          _box(saved >= 0 ? 'Saved' : 'Overspent', formatMoney(saved.abs())),
        ]),
        _heading('Spending by category'),
        if (cats.isEmpty)
          pw.Text('No expenses this month.')
        else
          _table(
            ['Category', 'Amount', 'Share'],
            [for (final e in cats) [e.key, formatMoney(e.value), '${(e.value / expense * 100).round()}%']],
            right: {1, 2},
          ),
        if (budgets.limits.isNotEmpty) ...[
          _heading('Budgets'),
          _table(
            ['Category', 'Limit', 'Spent', 'Status'],
            [
              for (final b in budgets.limits.entries)
                [
                  b.key,
                  formatMoney(b.value),
                  formatMoney(totals[b.key] ?? 0),
                  (totals[b.key] ?? 0) >= b.value
                      ? 'Over budget'
                      : (totals[b.key] ?? 0) >= b.value * 0.8
                          ? 'Above 80%'
                          : 'OK',
                ]
            ],
            right: {1, 2},
          ),
        ],
        _heading('Transactions (${items.length})'),
        if (items.isEmpty)
          pw.Text('No transactions this month.')
        else
          _table(
            ['Date', 'Type', 'Category', 'Note', 'Amount'],
            [
              for (final t in items)
                [
                  formatDate(t.date, english: true),
                  t.isIncome ? 'Income' : 'Expense',
                  t.category,
                  _safe(t.note ?? ''),
                  '${t.isIncome ? '+' : '-'} ${formatMoney(t.amount)}',
                ]
            ],
            right: {4},
          ),
        pw.SizedBox(height: 20),
        pw.Text('Generated by Finance Assistant on ${formatDate(DateTime.now(), english: true)}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
      ],
    ));

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/finance_report_${dbDate(month).substring(0, 7)}.pdf');
    await file.writeAsBytes(await doc.save());
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path)],
      subject: 'Finance report ${monthLabel(month, english: true)}',
    ));
  }
}
