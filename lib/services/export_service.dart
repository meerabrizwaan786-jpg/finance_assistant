import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../core/formatters.dart';
import '../models/transaction.dart';

class ExportService {
  static String _cell(String v) => '"${v.replaceAll('"', '""')}"';

  static Future<void> shareCsv(List<TransactionModel> items) async {
    final b = StringBuffer('Date,Type,Category,Amount (PKR),Note\n');
    for (final t in items) {
      b.writeln([
        dbDate(t.date),
        t.type,
        _cell(t.category),
        t.amount,
        _cell(t.note ?? ''),
      ].join(','));
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/transactions_${dbDate(DateTime.now())}.csv');
    await file.writeAsString(b.toString());
    await SharePlus.instance.share(ShareParams(
      files: [XFile(file.path)],
      subject: 'My transactions',
      text: 'Transactions exported from Finance Assistant',
    ));
  }
}
