$ErrorActionPreference = 'Stop'
if (-not (Test-Path 'pubspec.yaml')) { Write-Host 'Open the terminal inside the finance_assistant folder first.' -ForegroundColor Red; exit 1 }
if (-not (Test-Path 'lib\firebase_options.dart')) { Write-Host 'lib\firebase_options.dart is missing. Run: flutterfire configure  (then run this script again)' -ForegroundColor Red; exit 1 }
Write-Host 'Adding packages...' -ForegroundColor Cyan
flutter pub add pdf "local_auth:^2.3.0" firebase_core firebase_auth cloud_firestore
if ($LASTEXITCODE -ne 0) { Write-Host 'flutter pub add failed - check your internet and run the script again.' -ForegroundColor Red; exit 1 }

# The database is now Cloud Firestore: SQLite (sqflite) is no longer used
$pub = Get-Content 'pubspec.yaml' -Raw
if ($pub -match '(?m)^\s+sqflite:') { flutter pub remove sqflite }
foreach ($old in @('lib\data\database_helper.dart', 'lib\data\user_repository.dart')) {
  if (Test-Path $old) { Remove-Item $old; Write-Host "  removed $old (old SQLite code)" }
}

# Security rules to paste in Firebase console -> Firestore Database -> Rules
@'
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId}/{document=**} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
  }
}
'@ | Set-Content -Encoding ascii 'firestore.rules'
Write-Host '  firestore.rules created'

# Firebase needs Android 6.0 (API 23) or newer
foreach ($gp in @('android\app\build.gradle.kts', 'android\app\build.gradle')) {
  if (Test-Path $gp) {
    $c = Get-Content $gp -Raw
    if ($gp.EndsWith('.kts')) { $c = $c -replace 'minSdk\s*=\s*flutter\.minSdkVersion', 'minSdk = maxOf(23, flutter.minSdkVersion)' }
    else { $c = $c -replace 'minSdk(Version)?\s*=?\s*flutter\.minSdkVersion', 'minSdk = Math.max(23, flutter.minSdkVersion)' }
    [IO.File]::WriteAllText((Join-Path (Get-Location) $gp), $c)
    Write-Host "  $gp checked (minSdk 23+)"
  }
}
flutter pub add dev:flutter_launcher_icons dev:flutter_native_splash

# Fingerprint needs FlutterFragmentActivity
$ma = Get-ChildItem 'android\app\src\main' -Recurse -Include 'MainActivity.kt','MainActivity.java' | Select-Object -First 1
if ($ma) {
  $c = Get-Content $ma.FullName -Raw
  if ($c -notmatch 'FlutterFragmentActivity') { $c = $c.Replace('FlutterActivity', 'FlutterFragmentActivity'); Set-Content $ma.FullName $c -NoNewline }
  Write-Host '  MainActivity updated'
} else { Write-Host 'MainActivity not found - tell Claude' -ForegroundColor Yellow }

# Permissions: internet (AI) and biometric (fingerprint)
$m = 'android\app\src\main\AndroidManifest.xml'
$c = Get-Content $m -Raw
if ($c -notmatch 'android.permission.INTERNET') { $c = $c.Replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>' + "`r`n    " + '<application') }
if ($c -notmatch 'USE_BIOMETRIC') { $c = $c.Replace('<application', '<uses-permission android:name="android.permission.USE_BIOMETRIC"/>' + "`r`n    " + '<application') }
Set-Content $m $c -NoNewline
Write-Host '  AndroidManifest updated'

New-Item -ItemType Directory -Force 'lib\core' | Out-Null
@'
import 'package:flutter/material.dart';

class AppColors {
  static const primary = Color(0xFF64748B); // slate (#64748b)
  static const dark = Color(0xFF334155); // slate 700
  static const light = Color(0xFFF1F5F9); // slate 100
  static const background = Color(0xFFF8FAFC); // slate 50
  static const accent = Color(0xFFFF7A3D); // orange
  static const blue = Color(0xFF1E293B); // slate 800, second gradient colour
  static const navBar = Color(0xFF0F172A); // slate 900
  static const income = Color(0xFF2E7D32);
  static const expense = Color(0xFFC62828);
  static const warning = Color(0xFFEF6C00);
}

/// Colours that change between light and dark mode.
extension AppThemeColors on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get softBg => isDark ? const Color(0xFF1E293B) : AppColors.light;
  Color get strongText => isDark ? const Color(0xFFCBD5E1) : AppColors.dark;
  Color get navBarColor => isDark ? const Color(0xFF1E293B) : AppColors.navBar;
}

class AppTheme {
  static ThemeData get lightTheme => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          primary: AppColors.primary,
        ),
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.dark,
          elevation: 0,
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0)),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );

  static ThemeData get darkTheme => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
        ),
        appBarTheme: const AppBarTheme(elevation: 0),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        floatingActionButtonTheme: const FloatingActionButtonThemeData(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
}
'@ | Set-Content -Encoding utf8 'lib\core\app_theme.dart'

New-Item -ItemType Directory -Force 'lib\core' | Out-Null
@'
import 'package:flutter/material.dart';

class CategoryInfo {
  final String name;
  final IconData icon;
  final Color color;
  const CategoryInfo(this.name, this.icon, this.color);
}

const expenseCategories = [
  CategoryInfo('Food', Icons.restaurant, Color(0xFFEF6C00)),
  CategoryInfo('Transport', Icons.directions_bus, Color(0xFF1565C0)),
  CategoryInfo('Shopping', Icons.shopping_bag, Color(0xFF8E24AA)),
  CategoryInfo('Bills', Icons.receipt_long, Color(0xFFC62828)),
  CategoryInfo('Education', Icons.school, Color(0xFF00838F)),
  CategoryInfo('Health', Icons.local_hospital, Color(0xFF2E7D32)),
  CategoryInfo('Entertainment', Icons.movie, Color(0xFFD81B60)),
  CategoryInfo('Other', Icons.category, Color(0xFF757575)),
];

const incomeCategories = [
  CategoryInfo('Salary', Icons.work, Color(0xFF2E7D32)),
  CategoryInfo('Pocket Money', Icons.wallet, Color(0xFF00796B)),
  CategoryInfo('Freelance', Icons.laptop, Color(0xFF3949AB)),
  CategoryInfo('Gift', Icons.card_giftcard, Color(0xFFD81B60)),
  CategoryInfo('Other Income', Icons.attach_money, Color(0xFF757575)),
];

CategoryInfo categoryInfo(String name) {
  for (final c in [...expenseCategories, ...incomeCategories]) {
    if (c.name == name) return c;
  }
  return const CategoryInfo('Other', Icons.category, Color(0xFF757575));
}
'@ | Set-Content -Encoding utf8 'lib\core\constants.dart'

New-Item -ItemType Directory -Force 'lib\core' | Out-Null
@'
import 'dart:math';
import '../data/transaction_repository.dart';
import '../models/transaction.dart';

/// Inserts realistic sample data for last month and this month.
Future<void> insertDemoData() async {
  final repo = TransactionRepository();
  final items = <TransactionModel>[];
  final r = Random(7);
  final now = DateTime.now();
  final thisMonth = DateTime(now.year, now.month, 1);
  final lastMonth = DateTime(now.year, now.month - 1, 1);

  const samples = [
    ('Food', 'Lunch', 300, 1200),
    ('Food', 'Groceries', 1500, 4000),
    ('Transport', 'Careem ride', 250, 900),
    ('Transport', 'Fuel', 1000, 3000),
    ('Shopping', 'Clothes', 2000, 6000),
    ('Bills', 'Mobile package', 500, 1500),
    ('Education', 'Books', 800, 2500),
    ('Entertainment', 'Cinema', 800, 1500),
    ('Health', 'Medicine', 400, 1500),
  ];

  for (final m in [lastMonth, thisMonth]) {
    final isThisMonth = m == thisMonth;
    final days = isThisMonth ? now.day : DateTime(m.year, m.month + 1, 0).day;

    items.add(TransactionModel(
        type: 'income', amount: 60000, category: 'Salary',
        date: m, note: 'Monthly salary'));
    items.add(TransactionModel(
        type: 'income', amount: 8000, category: 'Freelance',
        date: DateTime(m.year, m.month, min(10, days)), note: 'Logo design'));
    items.add(TransactionModel(
        type: 'expense', amount: 4500, category: 'Bills',
        date: DateTime(m.year, m.month, min(5, days)), note: 'Electricity bill'));

    final count = isThisMonth ? 16 : 12; // a bit more spending this month
    for (var i = 0; i < count; i++) {
      final s = samples[r.nextInt(samples.length)];
      final amount = ((s.$3 + r.nextInt(s.$4 - s.$3)) ~/ 50) * 50;
      items.add(TransactionModel(
        type: 'expense',
        amount: amount,
        category: s.$1,
        note: s.$2,
        date: DateTime(m.year, m.month, 1 + r.nextInt(days)),
      ));
    }
  }
  // One batch write to Cloud Firestore instead of ~30 separate writes
  await repo.insertMany(items);
}
'@ | Set-Content -Encoding utf8 'lib\core\demo_data.dart'

New-Item -ItemType Directory -Force 'lib\core' | Out-Null
@'
import 'package:intl/intl.dart';
import 'strings.dart';

final _money = NumberFormat.decimalPattern('en_US');

String _locale(bool english) => (S.urdu && !english) ? 'ur' : 'en_US';

/// 12500 -> "Rs. 12,500"
String formatMoney(int amount) => 'Rs. ${_money.format(amount)}';

/// For showing on screen: "5 Nov 2026" (Urdu month names when Urdu is on)
String formatDate(DateTime d, {bool english = false}) =>
    DateFormat('d MMM yyyy', _locale(english)).format(d);

/// For saving in the database: "2026-11-05" (always English digits and format)
String dbDate(DateTime d) => DateFormat('yyyy-MM-dd', 'en_US').format(d);

/// "November 2026"
String monthLabel(DateTime d, {bool english = false}) =>
    DateFormat('MMMM yyyy', _locale(english)).format(d);

/// "Nov" (Urdu month name when Urdu is on)
String shortMonth(DateTime d, {bool english = false}) =>
    DateFormat(S.urdu && !english ? 'MMMM' : 'MMM', _locale(english)).format(d);
'@ | Set-Content -Encoding utf8 'lib\core\formatters.dart'

New-Item -ItemType Directory -Force 'lib\core' | Out-Null
@'
/// The user who is logged in right now (their Firebase Authentication uid).
/// Every Cloud Firestore path starts with users/{uid}, so each user only
/// ever sees their own data.
class Session {
  static String uid = '';

  /// Kept for older code that builds keys such as 'last_insight_<user>'.
  static String get userId => uid;
}
'@ | Set-Content -Encoding utf8 'lib\core\session.dart'

New-Item -ItemType Directory -Force 'lib\core' | Out-Null
@'
import 'urdu_strings.dart';

/// Simple translation helper. English text is the key; Urdu comes from urduStrings.
class S {
  static bool urdu = false;
}

/// tr('Spent {0} of {1}', [a, b]) -> translated text with values filled in.
String tr(String en, [List<Object?> args = const []]) {
  var s = S.urdu ? (urduStrings[en] ?? en) : en;
  for (var i = 0; i < args.length; i++) {
    s = s.replaceAll('{$i}', '${args[i]}');
  }
  return s;
}

/// Category names are saved in English in the database and translated only for display.
String trCat(String category) => tr(category);
'@ | Set-Content -Encoding utf8 'lib\core\strings.dart'

New-Item -ItemType Directory -Force 'lib\core' | Out-Null
@'
/// Urdu translations. The English text is the key.
const urduStrings = <String, String>{
  'Spent {0} of {1}': '{1} میں سے {0} خرچ',
  'Please enter your name': 'براہ کرم اپنا نام درج کریں',
  'Name cannot contain numbers': 'نام میں ہندسے نہیں ہو سکتے',
  'Name can only contain letters and spaces': 'نام میں صرف حروف اور خالی جگہ ہو سکتی ہے',
  'Name is too short': 'نام بہت چھوٹا ہے',
  'Please enter your email': 'براہ کرم اپنا ای میل درج کریں',
  'Please enter a valid email': 'براہ کرم درست ای میل درج کریں',
  'Password must be at least 6 characters': 'پاس ورڈ کم از کم 6 حروف کا ہونا چاہیے',
  'You have exceeded your {0} budget. Spent {1} of {2} ({3} over).': 'آپ اپنے {0} بجٹ سے تجاوز کر گئے ہیں۔ {2} میں سے {1} خرچ ({3} زیادہ)۔',
  'Careful: your {0} budget is at {1}%. {2} left.': 'خیال کریں: آپ کا {0} بجٹ {1}% تک پہنچ گیا ہے۔ {2} باقی۔',
  'No expenses recorded this month yet. Add a few to get tips.': 'اس مہینے ابھی کوئی خرچ درج نہیں ہوا۔ مشورے حاصل کرنے کے لیے کچھ خرچ شامل کریں۔',
  'Your highest spending is {0}: {1} ({2}% of expenses).': 'آپ کا سب سے زیادہ خرچ {0} پر ہے: {1} (کل خرچ کا {2}%)۔',
  'You have saved {0} ({1}% of income) this month.': 'آپ نے اس مہینے {0} بچائے ہیں (آمدنی کا {1}%)۔',
  'You spent {0} more than you earned this month.': 'آپ نے اس مہینے اپنی آمدنی سے {0} زیادہ خرچ کیے۔',
  '{0} spending is up by {1} compared with last month.': 'پچھلے مہینے کے مقابلے میں {0} پر خرچ {1} بڑھ گیا ہے۔',
  '{0} is over budget ({1} of {2}).': '{0} بجٹ سے زیادہ ہو گیا ہے ({2} میں سے {1})۔',
  '{0} has used {1}% of its budget.': '{0} نے اپنے بجٹ کا {1}% استعمال کر لیا ہے۔',
  'Transaction updated': 'لین دین اپ ڈیٹ ہو گیا',
  'Transaction saved': 'لین دین محفوظ ہو گیا',
  'Delete transaction?': 'لین دین حذف کریں؟',
  'This cannot be undone.': 'یہ عمل واپس نہیں ہو سکتا۔',
  'Cancel': 'منسوخ',
  'Delete': 'حذف کریں',
  'Transaction deleted': 'لین دین حذف ہو گیا',
  'Could not delete this transaction. Please try again.': 'یہ لین دین حذف نہیں ہو سکا۔ دوبارہ کوشش کریں۔',
  'Edit Transaction': 'لین دین میں ترمیم',
  'Add Transaction': 'لین دین شامل کریں',
  'Expense': 'خرچ',
  'Income': 'آمدنی',
  'Amount': 'رقم',
  'Enter an amount greater than 0': '0 سے زیادہ رقم درج کریں',
  'Category': 'زمرہ',
  'Please choose a category': 'براہ کرم ایک زمرہ منتخب کریں',
  'Date': 'تاریخ',
  'Note (optional)': 'نوٹ (اختیاری)',
  'Update': 'اپ ڈیٹ کریں',
  'Save': 'محفوظ کریں',
  'Saved and added for this month': 'محفوظ ہو گیا اور اس مہینے کے لیے شامل کر دیا گیا',
  'Saved. It will be added on day {0} of each month': 'محفوظ ہو گیا۔ یہ ہر مہینے کی {0} تاریخ کو شامل ہوگا',
  'Add recurring': 'بار بار ہونے والا شامل کریں',
  'Amount every month': 'ہر مہینے کی رقم',
  'Day of the month': 'مہینے کی تاریخ',
  'Day {0}': 'تاریخ {0}',
  'Name (for example "Hostel rent")': 'نام (مثلاً "ہاسٹل کا کرایہ")',
  'AI Insights': 'AI مشورے',
  'Get personal advice based on this month\'s spending.': 'اس مہینے کے خرچ کی بنیاد پر ذاتی مشورہ حاصل کریں۔',
  'Only a short summary (totals by category) is sent. Your notes and single transactions never leave the phone.': 'صرف ایک مختصر خلاصہ (زمرہ وار کل رقم) بھیجا جاتا ہے۔ آپ کے نوٹس اور انفرادی لین دین کبھی فون سے باہر نہیں جاتے۔',
  'Quick tips': 'فوری مشورے',
  'Generate AI insights': 'AI مشورے حاصل کریں',
  'Refresh AI insights': 'AI مشورے دوبارہ حاصل کریں',
  'Ask AI a question': 'AI سے سوال پوچھیں',
  'Analysing your spending...': 'آپ کے خرچ کا تجزیہ ہو رہا ہے...',
  'Retry': 'دوبارہ کوشش کریں',
  'Saved result from': 'محفوظ شدہ نتیجہ',
  'Updated': 'اپ ڈیٹ',
  'This is general guidance, not professional financial advice.': 'یہ عمومی رہنمائی ہے، پیشہ ورانہ مالی مشورہ نہیں۔',
  'Analytics': 'تجزیہ',
  'Monthly PDF report': 'ماہانہ PDF رپورٹ',
  'Previous month': 'پچھلا مہینہ',
  'Next month': 'اگلا مہینہ',
  '{0}: spent {1}': '{0}: {1} خرچ',
  '{0}: no spending': '{0}: کوئی خرچ نہیں',
  'Spending breakdown': 'خرچ کی تفصیل',
  'Top category: {0} ({1}% of spending)': 'سب سے بڑا زمرہ: {0} (خرچ کا {1}%)',
  'Spent': 'خرچ',
  'Spending per day': 'روزانہ خرچ',
  'No spending recorded in {0}': '{0} میں کوئی خرچ درج نہیں',
  '{0}% more than {1}': '{1} سے {0}% زیادہ',
  '{0}% less than {1}': '{1} سے {0}% کم',
  'Income vs expenses': 'آمدنی بمقابلہ خرچ',
  'Last 6 months': 'پچھلے 6 مہینے',
  'No income or expenses in these months yet.': 'ان مہینوں میں ابھی کوئی آمدنی یا خرچ نہیں۔',
  'Expenses': 'اخراجات',
  'Expenses by category': 'زمرہ وار خرچ',
  'No expenses in this month yet.': 'اس مہینے میں ابھی کوئی خرچ نہیں۔',
  'Limit {0} | Over by {1}': 'حد {0} | {1} زیادہ',
  'Limit {0} | {1} left': 'حد {0} | {1} باقی',
  'Could not reach the AI. Check your internet and try again.': 'AI سے رابطہ نہیں ہو سکا۔ اپنا انٹرنیٹ چیک کریں اور دوبارہ کوشش کریں۔',
  'Ask anything about your spending': 'اپنے خرچ کے بارے میں کچھ بھی پوچھیں',
  'Answers are based on your monthly totals. Notes and single transactions are never sent.': 'جوابات آپ کی ماہانہ کل رقم پر مبنی ہیں۔ نوٹس اور انفرادی لین دین کبھی نہیں بھیجے جاتے۔',
  'Ask AI': 'AI سے پوچھیں',
  'New chat': 'نئی گفتگو',
  'Thinking...': 'سوچ رہا ہے...',
  'Ask a question...': 'سوال لکھیں...',
  'Send': 'بھیجیں',
  'Your account and data are stored securely in Firebase.': 'آپ کا اکاؤنٹ اور ڈیٹا Firebase میں محفوظ طریقے سے رکھا جاتا ہے۔',
  'Show password': 'پاس ورڈ دکھائیں',
  'Hide password': 'پاس ورڈ چھپائیں',
  'Recovery question': 'بحالی کا سوال',
  'Your answer': 'آپ کا جواب',
  'Used to reset your password if you forget it': 'پاس ورڈ بھولنے پر اسے دوبارہ بنانے کے لیے استعمال ہوگا',
  'Please enter an answer': 'براہ کرم جواب درج کریں',
  'Create your account': 'اپنا اکاؤنٹ بنائیں',
  'Track spending, stay on budget and get smart AI advice.': 'خرچ کا حساب رکھیں، بجٹ میں رہیں اور AI سے سمجھدار مشورہ لیں۔',
  'Full name': 'پورا نام',
  'Email': 'ای میل',
  'Password': 'پاس ورڈ',
  'Confirm password': 'پاس ورڈ کی تصدیق کریں',
  'Passwords do not match': 'پاس ورڈ ایک جیسے نہیں',
  'Create account': 'اکاؤنٹ بنائیں',
  'Already have an account? Log in': 'پہلے سے اکاؤنٹ ہے؟ لاگ ان کریں',
  'After changing your password from the email, log in here with the new password.': 'ای میل سے پاس ورڈ تبدیل کرنے کے بعد یہاں نئے پاس ورڈ سے لاگ ان کریں۔',
  'Welcome back': 'خوش آمدید',
  'Log in to continue': 'جاری رکھنے کے لیے لاگ ان کریں',
  'Please enter your password': 'براہ کرم اپنا پاس ورڈ درج کریں',
  'Forgot password?': 'پاس ورڈ بھول گئے؟',
  'Log in': 'لاگ ان',
  'Don\'t have an account? Sign up': 'اکاؤنٹ نہیں ہے؟ سائن اپ کریں',
  'Reset password': 'پاس ورڈ دوبارہ بنائیں',
  'Your account and all your data will be kept.': 'آپ کا اکاؤنٹ اور تمام ڈیٹا محفوظ رہے گا۔',
  'Enter your email and we will send you a link to choose a new password.': 'اپنا ای میل درج کریں، ہم آپ کو نیا پاس ورڈ بنانے کا لنک بھیجیں گے۔',
  'We sent a password reset link to {0}.': 'ہم نے پاس ورڈ ری سیٹ کا لنک {0} پر بھیج دیا ہے۔',
  'Open the email, choose a new password, then come back and log in. Check your spam folder if you do not see it.': 'ای میل کھولیں، نیا پاس ورڈ منتخب کریں، پھر واپس آ کر لاگ ان کریں۔ اگر ای میل نظر نہ آئے تو اسپیم فولڈر دیکھیں۔',
  'Back to log in': 'لاگ ان پر واپس جائیں',
  'Send reset link': 'ری سیٹ لنک بھیجیں',
  '{0} budget': '{0} کا بجٹ',
  'Monthly limit': 'ماہانہ حد',
  'Remove': 'ہٹائیں',
  'Budget': 'بجٹ',
  'Tap a category to set a monthly limit. You will get an alert at 80% and 100%.': 'ماہانہ حد مقرر کرنے کے لیے کسی زمرے پر ٹیپ کریں۔ 80% اور 100% پر آپ کو اطلاع ملے گی۔',
  'Spent {0} of {1} budgeted': 'بجٹ {1} میں سے {0} خرچ',
  'Set limit': 'حد مقرر کریں',
  'Spent {0} this month - no limit set': 'اس مہینے {0} خرچ - کوئی حد مقرر نہیں',
  '{0} of {1}': '{1} میں سے {0}',
  '{0} left': '{0} باقی',
  'Over by {0}': '{0} زیادہ',
  'New savings goal': 'نیا بچت کا ہدف',
  'Goal name (e.g. New laptop)': 'ہدف کا نام (مثلاً نیا لیپ ٹاپ)',
  'Target amount': 'ہدف کی رقم',
  'Create': 'بنائیں',
  'Withdraw': 'نکالیں',
  'Add money': 'رقم شامل کریں',
  'Congratulations! You reached your goal "{0}"': 'مبارک ہو! آپ نے اپنا ہدف "{0}" حاصل کر لیا',
  'Delete this goal?': 'یہ ہدف حذف کریں؟',
  '"{0}" and its progress will be removed.': '"{0}" اور اس کی پیش رفت ختم ہو جائے گی۔',
  'Savings goals': 'بچت کے اہداف',
  'New goal': 'نیا ہدف',
  'No savings goals yet.\nCreate one, like "New laptop" or "Eid shopping".': 'ابھی کوئی بچت کا ہدف نہیں۔\nایک بنائیں، جیسے "نیا لیپ ٹاپ" یا "عید کی شاپنگ"۔',
  'Total saved for goals: {0}': 'اہداف کے لیے کل بچت: {0}',
  'Delete goal': 'ہدف حذف کریں',
  'Goal reached!': 'ہدف حاصل ہو گیا!',
  '{0} to go': '{0} باقی',
  'Add / withdraw': 'شامل کریں / نکالیں',
  'Today': 'آج',
  'Yesterday': 'کل',
  'UNDO': 'واپس کریں',
  'Edit': 'ترمیم',
  'History': 'تاریخچہ',
  'Export CSV': 'CSV ایکسپورٹ کریں',
  'Search notes or categories': 'نوٹس یا زمرے تلاش کریں',
  'Swipe a transaction or press and hold it to delete.': 'حذف کرنے کے لیے لین دین کو سوائپ کریں یا دبا کر رکھیں۔',
  'No transactions match your search or filters.': 'آپ کی تلاش یا فلٹر سے کوئی لین دین نہیں ملا۔',
  'No transactions yet.\nTap + to add your first one.': 'ابھی کوئی لین دین نہیں۔\nپہلا شامل کرنے کے لیے + دبائیں۔',
  'Clear filters': 'فلٹر صاف کریں',
  'Good morning': 'صبح بخیر',
  'Good afternoon': 'سہ پہر بخیر',
  'Good evening': 'شام بخیر',
  'Recent transactions': 'حالیہ لین دین',
  'View all': 'سب دیکھیں',
  'No transactions yet.\nAdd your first one.': 'ابھی کوئی لین دین نہیں۔\nاپنا پہلا لین دین شامل کریں۔',
  'Add transaction': 'لین دین شامل کریں',
  'Your data is saved securely in the cloud.': 'آپ کا ڈیٹا کلاؤڈ میں محفوظ طریقے سے رکھا جاتا ہے۔',
  'Available Balance': 'دستیاب بیلنس',
  'Card Holder': 'نام',
  'Budget left this month: {0}': 'اس مہینے بجٹ باقی: {0}',
  'Over budget by {0}': 'بجٹ سے {0} زیادہ',
  'Label': 'زمرہ',
  'Added {0} recurring transaction(s) for this month': 'اس مہینے کے لیے {0} بار بار ہونے والے لین دین شامل کیے گئے',
  'Unlock Finance Assistant': 'مالیاتی معاون کو کھولیں',
  'Enter your PIN': 'اپنا PIN درج کریں',
  'Create a 4-digit PIN': '4 ہندسوں کا PIN بنائیں',
  'Confirm your PIN': 'اپنے PIN کی تصدیق کریں',
  'Enter PIN to turn off app lock': 'ایپ لاک بند کرنے کے لیے PIN درج کریں',
  'Wrong PIN, try again': 'غلط PIN، دوبارہ کوشش کریں',
  'PINs did not match. Start again.': 'PIN ایک جیسے نہیں تھے۔ دوبارہ شروع کریں۔',
  'Wrong PIN': 'غلط PIN',
  'Stop this recurring transaction?': 'یہ بار بار ہونے والا لین دین بند کریں؟',
  'Transactions that were already added will stay in your history.': 'جو لین دین پہلے شامل ہو چکے ہیں وہ تاریخچے میں رہیں گے۔',
  'Stop': 'بند کریں',
  'Recurring transactions': 'بار بار ہونے والے لین دین',
  'No recurring transactions yet.\nAdd rent, fees, salary or subscriptions once and they are added automatically every month.': 'ابھی کوئی بار بار ہونے والا لین دین نہیں۔\nکرایہ، فیس، تنخواہ یا سبسکرپشن ایک بار شامل کریں، یہ ہر مہینے خود بخود شامل ہو جائیں گے۔',
  'Each item is added to your transactions automatically on its day every month, when you open the app.': 'ہر آئٹم ہر مہینے اپنی تاریخ پر، ایپ کھولنے پر، خود بخود آپ کے لین دین میں شامل ہو جاتا ہے۔',
  '{0} | every month on day {1}': '{0} | ہر مہینے کی {1} تاریخ',
  'Your name': 'آپ کا نام',
  'Testing the AI connection...': 'AI کنکشن چیک ہو رہا ہے...',
  'AI is working': 'AI کام کر رہا ہے',
  'AI is not working': 'AI کام نہیں کر رہا',
  'The app connected to the Claude API successfully.': 'ایپ کامیابی سے Claude API سے جڑ گئی۔',
  'OK': 'ٹھیک ہے',
  'App lock turned on': 'ایپ لاک آن ہو گیا',
  'App lock turned off': 'ایپ لاک بند ہو گیا',
  'Change password': 'پاس ورڈ تبدیل کریں',
  'Current password': 'موجودہ پاس ورڈ',
  'New password': 'نیا پاس ورڈ',
  'Password changed': 'پاس ورڈ تبدیل ہو گیا',
  'Fingerprint is not available. Add a fingerprint in the phone settings first.': 'فنگر پرنٹ دستیاب نہیں۔ پہلے فون کی ترتیبات میں فنگر پرنٹ شامل کریں۔',
  'Confirm your fingerprint': 'اپنے فنگر پرنٹ کی تصدیق کریں',
  'Fingerprint unlock turned on': 'فنگر پرنٹ سے کھولنا آن ہو گیا',
  'Demo data added': 'ڈیمو ڈیٹا شامل ہو گیا',
  'All transactions deleted': 'تمام لین دین حذف ہو گئے',
  'Budget alerts will show again': 'بجٹ کی اطلاعات دوبارہ دکھائی جائیں گی',
  'Settings': 'ترتیبات',
  'Name': 'نام',
  'Log out': 'لاگ آؤٹ',
  'System': 'سسٹم',
  'Light': 'لائٹ',
  'Dark': 'ڈارک',
  'Rent, fees, salary or subscriptions added every month': 'کرایہ، فیس، تنخواہ یا سبسکرپشن جو ہر مہینے شامل ہوں',
  'Save towards things you want': 'اپنی پسندیدہ چیزوں کے لیے بچت کریں',
  'App lock (PIN)': 'ایپ لاک (PIN)',
  'Ask for a 4-digit PIN when the app opens': 'ایپ کھلنے پر 4 ہندسوں کا PIN مانگیں',
  'Unlock with fingerprint': 'فنگر پرنٹ سے کھولیں',
  'Use your fingerprint instead of typing the PIN': 'PIN لکھنے کے بجائے فنگر پرنٹ استعمال کریں',
  'Test AI connection': 'AI کنکشن چیک کریں',
  'Checks the API key and internet connection': 'API key اور انٹرنیٹ کنکشن چیک کرتا ہے',
  'Load demo data': 'ڈیمو ڈیٹا لوڈ کریں',
  'Adds sample transactions for 2 months': '2 مہینوں کے نمونہ لین دین شامل کرتا ہے',
  'Reset budget alerts': 'بجٹ اطلاعات دوبارہ ترتیب دیں',
  'Show 80% and 100% alerts again this month': 'اس مہینے 80% اور 100% کی اطلاعات دوبارہ دکھائیں',
  'Clear all transactions': 'تمام لین دین صاف کریں',
  'Your data is private': 'آپ کا ڈیٹا نجی ہے',
  'All transactions, budgets, goals and recurring items are stored in Cloud Firestore under your own account, protected by security rules so only you can read them. When you ask for AI insights, only monthly totals by category are sent to the AI. Your PIN is stored on this phone only as a secure hash.': 'تمام لین دین، بجٹ، اہداف اور بار بار ہونے والے اندراجات Cloud Firestore میں آپ کے اپنے اکاؤنٹ میں محفوظ ہوتے ہیں، اور سیکیورٹی رولز کی وجہ سے صرف آپ انہیں دیکھ سکتے ہیں۔ AI مشورہ مانگنے پر صرف زمرہ وار ماہانہ کل رقم AI کو بھیجی جاتی ہے۔ آپ کا PIN اس فون پر صرف محفوظ ہیش کی صورت میں رکھا جاتا ہے۔',
  'Not financial advice': 'مالی مشورہ نہیں',
  'AI insights are general guidance for learning and budgeting.': 'AI مشورے سیکھنے اور بجٹ بنانے کے لیے عمومی رہنمائی ہیں۔',
  'AI-Powered Personal Finance Assistant': 'AI سے چلنے والا ذاتی مالیاتی معاون',
  'Version 1.0.0\nBuilt with Flutter, Firebase (Auth + Cloud Firestore), Provider and the Claude API': 'ورژن 1.0.0\nFlutter، Firebase (Auth + Cloud Firestore)، Provider اور Claude API سے تیار کردہ',
  'Log out?': 'لاگ آؤٹ کریں؟',
  'You will need your email and password to log in again.': 'دوبارہ لاگ ان کے لیے آپ کو اپنا ای میل اور پاس ورڈ درکار ہوگا۔',
  'Finance Assistant': 'مالیاتی معاون',
  'Record income and expenses in seconds': 'سیکنڈوں میں آمدنی اور خرچ درج کریں',
  'See where your money goes': 'دیکھیں آپ کے پیسے کہاں جاتے ہیں',
  'Set budgets and get alerts': 'بجٹ مقرر کریں اور اطلاعات پائیں',
  'Get personal AI spending insights': 'AI سے ذاتی خرچ کے مشورے لیں',
  'What should we call you?': 'ہم آپ کو کس نام سے پکاریں؟',
  'Get started': 'شروع کریں',
  'Hi {0}! Need help with your money?': 'السلام علیکم {0}! کیا پیسوں کے معاملے میں مدد چاہیے؟',
  'Your AI assistant can explain your spending and give you tips.': 'آپ کا AI معاون آپ کے خرچ کی وضاحت کر سکتا ہے اور مشورے دے سکتا ہے۔',
  'Get spending insights': 'خرچ کے مشورے حاصل کریں',
  'Try asking': 'یہ پوچھ کر دیکھیں',
  'Need help? Ask AI': 'مدد چاہیے؟ AI سے پوچھیں',
  'AI assistant': 'AI معاون',
  'Balance: {0}': 'بیلنس: {0}',
  'Dark mode': 'ڈارک موڈ',
  'You have exceeded your {0} budget.': 'آپ اپنے {0} بجٹ سے تجاوز کر گئے ہیں۔',
  'Your {0} budget is at {1}%.': 'آپ کا {0} بجٹ {1}% تک پہنچ گیا ہے۔',
  'Limit {0} | Spent {1} | Over by {2}': 'حد {0} | خرچ {1} | {2} زیادہ',
  'Limit {0} | Spent {1} | {2} left': 'حد {0} | خرچ {1} | {2} باقی',
  '{0} categories over budget': '{0} زمرے بجٹ سے زیادہ',
  'Budget alerts': 'بجٹ کی اطلاعات',
  'Save for something, like a new laptop': 'کسی چیز کے لیے بچت کریں، جیسے نیا لیپ ٹاپ',
  'All': 'تمام',
  'Overview': 'خلاصہ',
  'What I noticed': 'میں نے کیا دیکھا',
  'What to do next': 'آگے کیا کریں',
  'Food': 'کھانا',
  'Transport': 'سفر',
  'Shopping': 'خریداری',
  'Bills': 'بل',
  'Education': 'تعلیم',
  'Health': 'صحت',
  'Entertainment': 'تفریح',
  'Other': 'دیگر',
  'Salary': 'تنخواہ',
  'Pocket Money': 'جیب خرچ',
  'Freelance': 'فری لانس',
  'Gift': 'تحفہ',
  'Other Income': 'دیگر آمدنی',
  'Profile': 'پروفائل',
  'Planning': 'منصوبہ بندی',
  'Security': 'سیکیورٹی',
  'Data': 'ڈیٹا',
  'Privacy': 'رازداری',
  'About': 'ایپ کے بارے میں',
  'Appearance': 'ظاہری شکل',
  'Language': 'زبان',
  'Where am I spending the most?': 'میں سب سے زیادہ کہاں خرچ کر رہا ہوں؟',
  'How can I save Rs. 5,000 this month?': 'میں اس مہینے 5,000 روپے کیسے بچا سکتا ہوں؟',
  'Am I on track with my budgets?': 'کیا میں اپنے بجٹ کے مطابق چل رہا ہوں؟',
  'Compare this month with last month': 'اس مہینے کا پچھلے مہینے سے موازنہ کریں',
  'The request took too long. Check your internet and try again.': 'درخواست میں بہت وقت لگا۔ اپنا انٹرنیٹ چیک کریں اور دوبارہ کوشش کریں۔',
  'Could not reach the AI. Check your internet connection and try again.': 'AI سے رابطہ نہیں ہو سکا۔ اپنا انٹرنیٹ کنکشن چیک کریں اور دوبارہ کوشش کریں۔',
  'API key is missing from the .env file.': '.env فائل میں API key موجود نہیں۔',
  'The API key is not valid.': 'API key درست نہیں ہے۔',
  'Too many requests. Please wait a minute and try again.': 'بہت زیادہ درخواستیں۔ ایک منٹ انتظار کریں اور دوبارہ کوشش کریں۔',
  'The AI service is busy. Please try again shortly.': 'AI سروس مصروف ہے۔ تھوڑی دیر بعد دوبارہ کوشش کریں۔',
  'Delete all transactions?': 'تمام لین دین حذف کریں؟',
  'Delete all': 'سب حذف کریں',
  'What is your favourite food?': 'آپ کا پسندیدہ کھانا کون سا ہے؟',
  'In which city were you born?': 'آپ کس شہر میں پیدا ہوئے؟',
  'What is the name of your best friend?': 'آپ کے سب سے اچھے دوست کا نام کیا ہے؟',
  'What was the name of your first school?': 'آپ کے پہلے اسکول کا نام کیا تھا؟',
  'The API key is not valid. Check the key in the .env file.': 'API key درست نہیں۔ .env فائل میں key چیک کریں۔',
  'This API key is not allowed to use the AI. Check your Claude Console account.': 'اس API key کو AI استعمال کرنے کی اجازت نہیں۔ اپنا Claude Console اکاؤنٹ چیک کریں۔',
  'Your API credit is too low. Add credit in the Claude Console (Billing).': 'آپ کا API کریڈٹ کم ہے۔ Claude Console (Billing) میں کریڈٹ شامل کریں۔',
  'No internet connection. Connect to Wi-Fi or mobile data and try again.': 'انٹرنیٹ کنکشن نہیں۔ وائی فائی یا موبائل ڈیٹا سے جڑیں اور دوبارہ کوشش کریں۔',
  'Secure connection failed. Check that the phone\'s date and time are correct.': 'محفوظ کنکشن ناکام رہا۔ چیک کریں کہ فون کی تاریخ اور وقت درست ہیں۔',
  'The AI returned an empty answer. Please try again.': 'AI نے خالی جواب دیا۔ دوبارہ کوشش کریں۔',
  'No AI model is available for this API key.': 'اس API key کے لیے کوئی AI ماڈل دستیاب نہیں۔',
  'An account with this email already exists. Please log in.': 'اس ای میل سے اکاؤنٹ پہلے سے موجود ہے۔ براہ کرم لاگ ان کریں۔',
  'No internet connection. Connect to the internet and try again.': 'انٹرنیٹ کنکشن نہیں۔ انٹرنیٹ سے جڑیں اور دوبارہ کوشش کریں۔',
  'Too many attempts. Please wait a few minutes and try again.': 'بہت زیادہ کوششیں۔ چند منٹ انتظار کریں اور دوبارہ کوشش کریں۔',
  'This account has been disabled.': 'یہ اکاؤنٹ بند کر دیا گیا ہے۔',
  'Email login is not turned on in Firebase. Enable Email/Password in the Firebase console.': 'Firebase میں ای میل لاگ ان آن نہیں۔ Firebase console میں Email/Password فعال کریں۔',
  'Please log out and log in again, then try once more.': 'براہ کرم لاگ آؤٹ کر کے دوبارہ لاگ ان کریں، پھر کوشش کریں۔',
  'Login failed. Please try again.': 'لاگ ان ناکام رہا۔ دوبارہ کوشش کریں۔',
  'Online login is not available. Check your internet connection and try again.': 'آن لائن لاگ ان دستیاب نہیں۔ اپنا انٹرنیٹ چیک کریں اور دوبارہ کوشش کریں۔',
  'No account with this email.': 'اس ای میل کا کوئی اکاؤنٹ نہیں۔',
  'Could not load your data. Check your internet and try again.': 'آپ کا ڈیٹا لوڈ نہیں ہو سکا۔ انٹرنیٹ چیک کریں اور دوبارہ کوشش کریں۔',
};
'@ | Set-Content -Encoding utf8 'lib\core\urdu_strings.dart'

New-Item -ItemType Directory -Force 'lib\core' | Out-Null
@'
import 'strings.dart';

final _anyDigit = RegExp(r'\p{N}', unicode: true); // 0-9 and Urdu/Arabic digits
final _lettersAndSpaces = RegExp(r'^[\p{L}\p{M}]+( [\p{L}\p{M}]+)*$', unicode: true);
final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Names may contain letters (English or Urdu) and single spaces between words.
String? validateName(String? v) {
  final value = (v ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
  if (value.isEmpty) return tr('Please enter your name');
  if (_anyDigit.hasMatch(value)) return tr('Name cannot contain numbers');
  if (!_lettersAndSpaces.hasMatch(value)) return tr('Name can only contain letters and spaces');
  if (value.length < 2) return tr('Name is too short');
  return null;
}

/// Cleans a valid name: trims and keeps single spaces.
String cleanName(String v) => v.trim().replaceAll(RegExp(r'\s+'), ' ');

String? validateEmail(String? v) {
  final value = (v ?? '').trim();
  if (value.isEmpty) return tr('Please enter your email');
  if (!_emailPattern.hasMatch(value)) return tr('Please enter a valid email');
  return null;
}

String? validatePassword(String? v) {
  if ((v ?? '').length < 6) return tr('Password must be at least 6 characters');
  return null;
}
'@ | Set-Content -Encoding utf8 'lib\core\validators.dart'

New-Item -ItemType Directory -Force 'lib\data' | Out-Null
@'
import '../models/budget.dart';
import 'firestore_db.dart';

/// Cloud Firestore reads and writes for budgets (users/{uid}/budgets).
/// The category name is the document id, so each category has one limit.
class BudgetRepository {
  static const _name = 'budgets';

  String _docId(String category) => category.replaceAll('/', '_');

  Future<List<Budget>> getAll() async {
    final rows = await FirestoreDb.readAll(_name);
    final list = rows.map(Budget.fromMap).toList()..sort((a, b) => a.category.compareTo(b.category));
    return list;
  }

  Future<void> save(Budget b) =>
      FirestoreDb.write(FirestoreDb.col(_name).doc(_docId(b.category)).set(b.toMap()));

  Future<void> delete(String category) =>
      FirestoreDb.write(FirestoreDb.col(_name).doc(_docId(category)).delete());
}
'@ | Set-Content -Encoding utf8 'lib\data\budget_repository.dart'

New-Item -ItemType Directory -Force 'lib\data' | Out-Null
@'
import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../core/session.dart';

/// Shared Cloud Firestore helpers.
///
/// Data layout (one folder per user):
///   users/{uid}                     name, email
///   users/{uid}/transactions/{id}   type, amount, category, date, note
///   users/{uid}/budgets/{category}  category, monthly_limit
///   users/{uid}/recurring/{id}      type, amount, category, note, day_of_month, last_added
///   users/{uid}/goals/{id}          name, target, saved, created
class FirestoreDb {
  FirestoreDb._();

  static FirebaseFirestore get db => FirebaseFirestore.instance;

  /// users/{uid} of the logged-in user.
  static DocumentReference<Map<String, dynamic>> get userDoc {
    if (Session.uid.isEmpty) throw StateError('No user is logged in');
    return db.collection('users').doc(Session.uid);
  }

  static CollectionReference<Map<String, dynamic>> col(String name) => userDoc.collection(name);

  /// Number ids keep the rest of the app unchanged: the document id is the
  /// number as text (for example "1733734567123456").
  static int _lastId = 0;
  static int newId() {
    var id = DateTime.now().microsecondsSinceEpoch;
    if (id <= _lastId) id = _lastId + 1;
    _lastId = id;
    return id;
  }

  static int idOf(String docId) => int.tryParse(docId) ?? docId.hashCode.abs();

  /// Waits for the server to confirm a write, but not forever: without
  /// internet Firestore saves the change on the phone and uploads it later,
  /// so the app must not freeze waiting for it.
  static Future<void> write(Future<void> action) async {
    try {
      await action.timeout(const Duration(seconds: 4));
    } on TimeoutException {
      debugPrint('Saved on the phone; it will sync when the internet is back.');
    }
  }

  /// Reads a collection (from the server when online, otherwise from the
  /// offline copy on the phone). Each map also gets its 'id'.
  static Future<List<Map<String, dynamic>>> readAll(String name) async {
    final snap = await col(name).get();
    return snap.docs.map((d) => <String, dynamic>{...d.data(), 'id': idOf(d.id)}).toList();
  }

  /// Deletes every document in a collection of the logged-in user.
  static Future<void> clear(String name) async {
    final snap = await col(name).get();
    for (var i = 0; i < snap.docs.length; i += 400) {
      final batch = db.batch();
      for (final d in snap.docs.skip(i).take(400)) {
        batch.delete(d.reference);
      }
      await write(batch.commit());
    }
  }
}
'@ | Set-Content -Encoding utf8 'lib\data\firestore_db.dart'

New-Item -ItemType Directory -Force 'lib\data' | Out-Null
@'
import '../models/goal.dart';
import '../models/recurring.dart';
import 'firestore_db.dart';

/// Cloud Firestore reads and writes for recurring transactions
/// (users/{uid}/recurring) and savings goals (users/{uid}/goals).
class PlanningRepository {
  // ---------- Recurring ----------
  Future<List<RecurringRule>> getRecurring() async {
    final rows = await FirestoreDb.readAll('recurring');
    final list = rows.map(RecurringRule.fromMap).toList();
    list.sort((a, b) {
      final byDay = a.dayOfMonth.compareTo(b.dayOfMonth);
      return byDay != 0 ? byDay : (a.id ?? 0).compareTo(b.id ?? 0);
    });
    return list;
  }

  Future<void> insertRecurring(RecurringRule r) {
    final map = r.toMap()..remove('id');
    return FirestoreDb.write(FirestoreDb.col('recurring').doc('${FirestoreDb.newId()}').set(map));
  }

  Future<void> deleteRecurring(int id) =>
      FirestoreDb.write(FirestoreDb.col('recurring').doc('$id').delete());

  Future<void> setLastAdded(int id, String month) =>
      FirestoreDb.write(FirestoreDb.col('recurring').doc('$id').update({'last_added': month}));

  // ---------- Goals ----------
  Future<List<Goal>> getGoals() async {
    final rows = await FirestoreDb.readAll('goals');
    return rows.map(Goal.fromMap).toList()..sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
  }

  Future<void> insertGoal(Goal g) {
    final map = g.toMap()..remove('id');
    return FirestoreDb.write(FirestoreDb.col('goals').doc('${FirestoreDb.newId()}').set(map));
  }

  Future<void> updateSaved(int id, int saved) =>
      FirestoreDb.write(FirestoreDb.col('goals').doc('$id').update({'saved': saved}));

  Future<void> deleteGoal(int id) => FirestoreDb.write(FirestoreDb.col('goals').doc('$id').delete());
}
'@ | Set-Content -Encoding utf8 'lib\data\planning_repository.dart'

New-Item -ItemType Directory -Force 'lib\data' | Out-Null
@'
import '../core/formatters.dart';
import '../models/transaction.dart';
import 'firestore_db.dart';

/// All Cloud Firestore reads and writes for transactions
/// (users/{uid}/transactions). Only the logged-in user's data is used.
class TransactionRepository {
  static const _name = 'transactions';

  Future<int> insert(TransactionModel t) async {
    final id = t.id ?? FirestoreDb.newId(); // keep the id when undoing a delete
    final map = t.toMap()..remove('id');
    await FirestoreDb.write(FirestoreDb.col(_name).doc('$id').set(map));
    return id;
  }

  /// Saves many transactions in one batch (used by demo data).
  Future<void> insertMany(List<TransactionModel> items) async {
    final batch = FirestoreDb.db.batch();
    for (final t in items) {
      final map = t.toMap()..remove('id');
      batch.set(FirestoreDb.col(_name).doc('${t.id ?? FirestoreDb.newId()}'), map);
    }
    await FirestoreDb.write(batch.commit());
  }

  Future<void> update(TransactionModel t) async {
    if (t.id == null) return;
    final map = t.toMap()..remove('id');
    await FirestoreDb.write(FirestoreDb.col(_name).doc('${t.id}').set(map));
  }

  /// Deletes exactly one transaction. Returns 1 when it was removed.
  Future<int> delete(int id) async {
    await FirestoreDb.write(FirestoreDb.col(_name).doc('$id').delete());
    return 1;
  }

  Future<void> deleteAll() => FirestoreDb.clear(_name);

  /// Newest first (by date, then by the time it was added).
  Future<List<TransactionModel>> getAll() async {
    final rows = await FirestoreDb.readAll(_name);
    final list = rows.map(TransactionModel.fromMap).toList();
    list.sort((a, b) {
      final byDate = dbDate(b.date).compareTo(dbDate(a.date));
      return byDate != 0 ? byDate : (b.id ?? 0).compareTo(a.id ?? 0);
    });
    return list;
  }

  /// Spending per category between start (included) and end (excluded).
  Future<Map<String, int>> categoryTotals(DateTime start, DateTime end) async {
    final from = dbDate(start), to = dbDate(end);
    final totals = <String, int>{};
    for (final t in await getAll()) {
      final d = dbDate(t.date);
      if (!t.isIncome && d.compareTo(from) >= 0 && d.compareTo(to) < 0) {
        totals[t.category] = (totals[t.category] ?? 0) + t.amount;
      }
    }
    return totals;
  }
}
'@ | Set-Content -Encoding utf8 'lib\data\transaction_repository.dart'

New-Item -ItemType Directory -Force 'lib' | Out-Null
@'
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'core/app_theme.dart';
import 'firebase_options.dart';
import 'providers/budget_provider.dart';
import 'providers/goals_provider.dart';
import 'providers/insights_provider.dart';
import 'providers/recurring_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/transaction_provider.dart';
import 'screens/main_shell.dart';
import 'screens/pin_screen.dart';
import 'screens/auth_screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    // The app still works without the key; AI screens explain what is missing
    debugPrint('Could not load .env: $e');
  }
  await initializeDateFormatting(); // month names in English and Urdu
  try {
    // Firebase Authentication (accounts) + Cloud Firestore (all data).
    // firebase_options.dart is created by "flutterfire configure".
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    SettingsProvider.firebaseReady = true;
  } catch (e) {
    // Without Firebase the login screen shows an error message
    debugPrint('Firebase could not start: $e');
  }
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsProvider()..load()),
        ChangeNotifierProvider(create: (_) => TransactionProvider()),
        ChangeNotifierProvider(create: (_) => BudgetProvider()),
        ChangeNotifierProvider(create: (_) => InsightsProvider()),
        ChangeNotifierProvider(create: (_) => RecurringProvider()),
        ChangeNotifierProvider(create: (_) => GoalsProvider()),
      ],
      child: const FinanceApp(),
    ),
  );
}

class FinanceApp extends StatefulWidget {
  const FinanceApp({super.key});

  @override
  State<FinanceApp> createState() => _FinanceAppState();
}

class _FinanceAppState extends State<FinanceApp> with WidgetsBindingObserver {
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed && _pausedAt != null) {
      if (DateTime.now().difference(_pausedAt!).inSeconds >= 30) {
        context.read<SettingsProvider>().lock();
      }
      _pausedAt = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    Widget home;
    if (!settings.loaded) {
      home = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else if (!settings.hasAccount) {
      home = const SignupScreen();
    } else if (!settings.loggedIn) {
      home = const LoginScreen();
    } else {
      home = const MainShell();
    }
    return MaterialApp(
      // A new key rebuilds every screen when the language changes
      key: ValueKey(settings.language),
      title: 'Finance Assistant',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: settings.themeMode,
      home: home,
      // Urdu is written right to left; the lock screen covers everything
      builder: (context, child) => Directionality(
        textDirection: settings.isUrdu ? TextDirection.rtl : TextDirection.ltr,
        child: Stack(
          children: [
            child ?? const SizedBox(),
            if (settings.isLocked)
              const Positioned.fill(child: PinScreen(mode: PinMode.unlock)),
          ],
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\main.dart'

New-Item -ItemType Directory -Force 'lib\models' | Out-Null
@'
class Budget {
  final String category;
  final int monthlyLimit;

  const Budget({required this.category, required this.monthlyLimit});

  Map<String, dynamic> toMap() => {
        'category': category,
        'monthly_limit': monthlyLimit,
      };

  factory Budget.fromMap(Map<String, dynamic> m) => Budget(
        category: m['category'] as String,
        monthlyLimit: (m['monthly_limit'] as num).toInt(),
      );
}
'@ | Set-Content -Encoding utf8 'lib\models\budget.dart'

New-Item -ItemType Directory -Force 'lib\models' | Out-Null
@'
class Goal {
  final int? id;
  final String name;
  final int target;
  final int saved;
  final DateTime created;

  const Goal({
    this.id,
    required this.name,
    required this.target,
    this.saved = 0,
    required this.created,
  });

  double get progress => target == 0 ? 0 : (saved / target).clamp(0, 1).toDouble();
  bool get reached => saved >= target;
  int get remaining => target - saved < 0 ? 0 : target - saved;

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'target': target,
        'saved': saved,
        'created': created.toIso8601String(),
      };

  factory Goal.fromMap(Map<String, dynamic> m) => Goal(
        id: m['id'] as int?,
        name: m['name'] as String,
        target: (m['target'] as num).toInt(),
        saved: (m['saved'] as num).toInt(),
        created: DateTime.parse(m['created'] as String),
      );
}
'@ | Set-Content -Encoding utf8 'lib\models\goal.dart'

New-Item -ItemType Directory -Force 'lib\models' | Out-Null
@'
class RecurringRule {
  final int? id;
  final String type; // 'income' or 'expense'
  final int amount;
  final String category;
  final String? note;
  final int dayOfMonth; // 1 to 28
  final String? lastAdded; // month already added, e.g. '2026-11'

  const RecurringRule({
    this.id,
    required this.type,
    required this.amount,
    required this.category,
    this.note,
    required this.dayOfMonth,
    this.lastAdded,
  });

  bool get isIncome => type == 'income';

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type,
        'amount': amount,
        'category': category,
        'note': note,
        'day_of_month': dayOfMonth,
        'last_added': lastAdded,
      };

  factory RecurringRule.fromMap(Map<String, dynamic> m) => RecurringRule(
        id: m['id'] as int?,
        type: m['type'] as String,
        amount: (m['amount'] as num).toInt(),
        category: m['category'] as String,
        note: m['note'] as String?,
        dayOfMonth: (m['day_of_month'] as num).toInt(),
        lastAdded: m['last_added'] as String?,
      );
}
'@ | Set-Content -Encoding utf8 'lib\models\recurring.dart'

New-Item -ItemType Directory -Force 'lib\models' | Out-Null
@'
import '../core/formatters.dart';

class TransactionModel {
  final int? id;
  final String type; // 'income' or 'expense'
  final int amount; // whole rupees
  final String category;
  final DateTime date;
  final String? note;

  const TransactionModel({
    this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.date,
    this.note,
  });

  bool get isIncome => type == 'income';

  Map<String, dynamic> toMap() => {
        'id': id,
        'type': type,
        'amount': amount,
        'category': category,
        'date': dbDate(date),
        'note': note,
      };

  factory TransactionModel.fromMap(Map<String, dynamic> m) => TransactionModel(
        id: m['id'] as int?,
        type: m['type'] as String,
        amount: (m['amount'] as num).toInt(),
        category: m['category'] as String,
        date: DateTime.parse(m['date'] as String),
        note: m['note'] as String?,
      );

  TransactionModel copyWith({int? id}) => TransactionModel(
        id: id ?? this.id,
        type: type,
        amount: amount,
        category: category,
        date: date,
        note: note,
      );
}
'@ | Set-Content -Encoding utf8 'lib\models\transaction.dart'

New-Item -ItemType Directory -Force 'lib\providers' | Out-Null
@'
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../core/strings.dart';
import '../data/budget_repository.dart';
import '../models/budget.dart';

/// How one category is doing against its monthly limit.
class BudgetStatus {
  final String category;
  final int limit;
  final int spent;
  const BudgetStatus(this.category, this.limit, this.spent);

  double get usage => limit == 0 ? 0 : spent / limit;
  bool get exceeded => spent > limit;
  bool get nearLimit => !exceeded && usage >= 0.8;
  int get overBy => spent - limit;
  int get left => limit - spent;
}

class BudgetProvider extends ChangeNotifier {
  final _repo = BudgetRepository();
  Map<String, int> _limits = {};

  Map<String, int> get limits => _limits;

  int? limitFor(String category) => _limits[category];

  /// Every budgeted category with its spending, worst first.
  /// [spentThisMonth] comes from TransactionProvider.categoryTotals(now),
  /// so the list is always up to date after any add, edit or delete.
  List<BudgetStatus> statuses(Map<String, int> spentThisMonth) {
    final list = [
      for (final e in _limits.entries) BudgetStatus(e.key, e.value, spentThisMonth[e.key] ?? 0),
    ]..sort((a, b) => b.usage.compareTo(a.usage));
    return list;
  }

  void clear() {
    _limits = {};
    notifyListeners();
  }

  Future<void> load() async {
    final list = await _repo.getAll();
    _limits = {for (final b in list) b.category: b.monthlyLimit};
    notifyListeners();
  }

  Future<void> setLimit(String category, int limit) async {
    await _repo.save(Budget(category: category, monthlyLimit: limit));
    await _resetAlerts(category);
    await load();
  }

  Future<void> remove(String category) async {
    await _repo.delete(category);
    await _resetAlerts(category);
    await load();
  }

  String _key(String category, int level) {
    final now = DateTime.now();
    return 'alert_${Session.userId}_${category}_${now.year}_${now.month}_$level';
  }

  Future<void> _resetAlerts(String category) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(category, 80));
    await prefs.remove(_key(category, 100));
  }

  /// Returns an alert once when a category crosses 80% or 100% this month.
  Future<({String text, bool over})?> checkAlert(String category, int spent) async {
    final limit = _limits[category];
    if (limit == null || limit <= 0) return null;
    final usage = spent / limit;
    final level = spent > limit ? 100 : (usage >= 0.8 ? 80 : 0);
    if (level == 0) return null;

    final prefs = await SharedPreferences.getInstance();
    final key = _key(category, level);
    if (prefs.getBool(key) ?? false) return null; // already shown this month
    await prefs.setBool(key, true);

    if (level == 100) {
      return (
        text: tr('You have exceeded your {0} budget. Spent {1} of {2} ({3} over).',
            [trCat(category), formatMoney(spent), formatMoney(limit), formatMoney(spent - limit)]),
        over: true,
      );
    }
    return (
      text: tr('Careful: your {0} budget is at {1}%. {2} left.',
          [trCat(category), (usage * 100).round(), formatMoney(limit - spent)]),
      over: false,
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\providers\budget_provider.dart'

New-Item -ItemType Directory -Force 'lib\providers' | Out-Null
@'
import 'package:flutter/foundation.dart';
import '../data/planning_repository.dart';
import '../models/goal.dart';

class GoalsProvider extends ChangeNotifier {
  final _repo = PlanningRepository();
  List<Goal> _goals = [];

  List<Goal> get goals => _goals;

  int get totalSaved => _goals.fold(0, (s, g) => s + g.saved);

  void clear() {
    _goals = [];
    notifyListeners();
  }

  Future<void> load() async {
    _goals = await _repo.getGoals();
    notifyListeners();
  }

  Future<void> add(String name, int target) async {
    await _repo.insertGoal(Goal(name: name.trim(), target: target, created: DateTime.now()));
    await load();
  }

  /// Positive amount adds money, negative amount withdraws. Never below zero.
  Future<void> changeSaved(Goal g, int amount) async {
    final newSaved = g.saved + amount;
    await _repo.updateSaved(g.id!, newSaved < 0 ? 0 : newSaved);
    await load();
  }

  Future<void> remove(Goal g) async {
    await _repo.deleteGoal(g.id!);
    await load();
  }
}
'@ | Set-Content -Encoding utf8 'lib\providers\goals_provider.dart'

New-Item -ItemType Directory -Force 'lib\providers' | Out-Null
@'
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/formatters.dart';
import '../core/session.dart';
import '../core/strings.dart';
import '../services/ai_service.dart';
import 'budget_provider.dart';
import 'transaction_provider.dart';

class InsightsProvider extends ChangeNotifier {
  final _ai = AiService();

  bool loading = false;
  String? result;
  String? error;
  DateTime? generatedAt;
  bool fromCache = false;

  // The saved AI result belongs to one user
  String get _resultKey => 'last_insight_${Session.userId}';
  String get _timeKey => 'last_insight_time_${Session.userId}';

  void clear() {
    result = null;
    error = null;
    generatedAt = null;
    fromCache = false;
    notifyListeners();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    error = null;
    result = prefs.getString(_resultKey);
    final t = prefs.getString(_timeKey);
    generatedAt = t == null ? null : DateTime.tryParse(t);
    fromCache = result != null;
    notifyListeners();
  }

  /// Small summary sent to the AI. No notes or single transactions are sent.
  Map<String, dynamic> buildSummary(TransactionProvider tx, BudgetProvider budgets) {
    final now = DateTime.now();
    final prev = DateTime(now.year, now.month - 1);
    return {
      'period': monthLabel(now, english: true),
      'currency': 'PKR',
      'day_of_month': now.day,
      'days_in_month': DateTime(now.year, now.month + 1, 0).day,
      'total_income': tx.monthIncome(now),
      'total_expenses': tx.monthExpense(now),
      'by_category': tx.categoryTotals(now),
      'last_month_total_expenses': tx.monthExpense(prev),
      'last_month_by_category': tx.categoryTotals(prev),
      'budgets': budgets.limits,
      'transaction_count': tx.inMonth(now).length,
    };
  }

  /// Offline tips calculated on the phone (always available).
  List<String> ruleTips(TransactionProvider tx, BudgetProvider budgets) {
    final now = DateTime.now();
    final prev = DateTime(now.year, now.month - 1);
    final totals = tx.categoryTotals(now);
    final spent = tx.monthExpense(now);
    final income = tx.monthIncome(now);
    if (spent == 0) {
      return [tr('No expenses recorded this month yet. Add a few to get tips.')];
    }

    final tips = <String>[];
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final top = sorted.first;
    tips.add(tr('Your highest spending is {0}: {1} ({2}% of expenses).',
        [trCat(top.key), formatMoney(top.value), (top.value / spent * 100).round()]));

    if (income > 0) {
      final saved = income - spent;
      tips.add(saved >= 0
          ? tr('You have saved {0} ({1}% of income) this month.', [formatMoney(saved), (saved / income * 100).round()])
          : tr('You spent {0} more than you earned this month.', [formatMoney(-saved)]));
    }

    final prevTotals = tx.categoryTotals(prev);
    String? biggest;
    var biggestRise = 0;
    for (final e in totals.entries) {
      final rise = e.value - (prevTotals[e.key] ?? 0);
      if (rise > biggestRise) {
        biggestRise = rise;
        biggest = e.key;
      }
    }
    if (biggest != null && prevTotals.isNotEmpty) {
      tips.add(tr('{0} spending is up by {1} compared with last month.', [trCat(biggest), formatMoney(biggestRise)]));
    }

    for (final e in budgets.limits.entries) {
      final s = totals[e.key] ?? 0;
      if (s >= e.value) {
        tips.add(tr('{0} is over budget ({1} of {2}).', [trCat(e.key), formatMoney(s), formatMoney(e.value)]));
      } else if (s >= e.value * 0.8) {
        tips.add(tr('{0} has used {1}% of its budget.', [trCat(e.key), (s / e.value * 100).round()]));
      }
    }
    return tips;
  }

  Future<void> generate(TransactionProvider tx, BudgetProvider budgets) async {
    loading = true;
    error = null;
    notifyListeners();
    try {
      result = await _ai.getInsights(buildSummary(tx, budgets));
      generatedAt = DateTime.now();
      fromCache = false;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_resultKey, result!);
      await prefs.setString(_timeKey, generatedAt!.toIso8601String());
    } on TimeoutException {
      error = 'The request took too long. Check your internet and try again.';
    } on AiException catch (e) {
      error = e.message;
    } catch (e) {
      debugPrint('AI error: $e');
      error = 'Could not reach the AI. Check your internet connection and try again.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
'@ | Set-Content -Encoding utf8 'lib\providers\insights_provider.dart'

New-Item -ItemType Directory -Force 'lib\providers' | Out-Null
@'
import 'package:flutter/foundation.dart';
import '../data/planning_repository.dart';
import '../data/transaction_repository.dart';
import '../models/recurring.dart';
import '../models/transaction.dart';

class RecurringProvider extends ChangeNotifier {
  final _repo = PlanningRepository();
  final _txRepo = TransactionRepository();
  List<RecurringRule> _rules = [];

  List<RecurringRule> get rules => _rules;

  void clear() {
    _rules = [];
    notifyListeners();
  }

  Future<void> load() async {
    _rules = await _repo.getRecurring();
    notifyListeners();
  }

  Future<void> add(RecurringRule r) async {
    await _repo.insertRecurring(r);
    await load();
  }

  Future<void> remove(RecurringRule r) async {
    await _repo.deleteRecurring(r.id!);
    await load();
  }

  /// Adds this month's transaction for every rule whose day has come
  /// and that was not added yet this month. Returns how many were added.
  Future<int> applyDue() async {
    final now = DateTime.now();
    final monthKey = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final rules = await _repo.getRecurring();
    var added = 0;
    for (final r in rules) {
      if (r.lastAdded == monthKey) continue; // already added this month
      if (now.day < r.dayOfMonth) continue; // its day has not come yet
      await _txRepo.insert(TransactionModel(
        type: r.type,
        amount: r.amount,
        category: r.category,
        date: DateTime(now.year, now.month, r.dayOfMonth),
        note: (r.note ?? '').isEmpty ? 'Recurring ${r.category}' : r.note,
      ));
      await _repo.setLastAdded(r.id!, monthKey);
      added++;
    }
    if (added > 0) await load();
    return added;
  }
}
'@ | Set-Content -Encoding utf8 'lib\providers\recurring_provider.dart'

New-Item -ItemType Directory -Force 'lib\providers' | Out-Null
@'
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:crypto/crypto.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/session.dart';
import '../core/strings.dart';
import '../data/firestore_db.dart';

/// Recovery questions from an older version (kept so old screens still compile;
/// password recovery is now done with Firebase's reset email).
const recoveryQuestions = [
  'What is your favourite food?',
  'In which city were you born?',
  'What is the name of your best friend?',
  'What was the name of your first school?',
];

/// Device settings (theme, language, PIN) and the logged-in account.
/// Accounts use Firebase Authentication; all money data is in Cloud Firestore.
class SettingsProvider extends ChangeNotifier {
  /// Set in main() when Firebase starts correctly.
  static bool firebaseReady = false;

  // ----- Device settings -----
  bool loaded = false;
  ThemeMode themeMode = ThemeMode.system;
  String language = 'en'; // 'en' or 'ur'
  bool get isUrdu => language == 'ur';

  // ----- Account -----
  bool hasAccount = false; // someone has logged in on this phone before
  bool loggedIn = false;
  String? userId; // Firebase uid
  String? name;
  String? email;
  String? lastEmail; // pre-fills the login form
  String? legacyName; // name typed in an older version (pre-fills sign up)
  bool needsRecovery = false; // not used any more (reset is by email)

  // ----- App lock for the logged-in user -----
  String? _pinHash;
  bool biometric = false;
  bool unlocked = false;
  bool get pinEnabled => _pinHash != null;
  bool get isLocked => loaded && loggedIn && pinEnabled && !unlocked;

  String _pinKey(String id) => 'pin_hash_$id';
  String _bioKey(String id) => 'biometric_$id';

  // ---------- Loading ----------
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    themeMode = ThemeMode.values[prefs.getInt('theme_mode') ?? 0];
    language = prefs.getString('language') ?? 'en';
    S.urdu = isUrdu;
    lastEmail = prefs.getString('last_email');
    legacyName = prefs.getString('user_name');

    // Firebase remembers the login, so the user stays logged in (also offline)
    final user = firebaseReady ? FirebaseAuth.instance.currentUser : null;
    if (user != null) {
      await _startSession(user, prefs);
      unlocked = false; // ask for the PIN when the app opens
    }
    hasAccount = lastEmail != null || user != null;
    loaded = true;
    notifyListeners();
  }

  Future<void> _startSession(User user, SharedPreferences prefs) async {
    Session.uid = user.uid;
    userId = user.uid;
    email = (user.email ?? '').toLowerCase();
    name = (user.displayName == null || user.displayName!.trim().isEmpty)
        ? email!.split('@').first
        : user.displayName;
    loggedIn = true;
    needsRecovery = false;
    _pinHash = prefs.getString(_pinKey(user.uid));
    biometric = prefs.getBool(_bioKey(user.uid)) ?? false;
    await prefs.setString('last_email', email!);
    lastEmail = email;
  }

  /// Saves name and email in users/{uid} (the profile document).
  Future<void> _saveProfile() async {
    if (userId == null) return;
    await FirestoreDb.write(FirestoreDb.userDoc.set({
      'name': name,
      'email': email,
      'updated': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true)));
  }

  Future<void> _finishLogin(User user) async {
    final prefs = await SharedPreferences.getInstance();
    await _startSession(user, prefs);
    hasAccount = true;
    unlocked = true; // the password is stronger than the PIN
    notifyListeners();
  }

  // ---------- Sign up / log in / log out (Firebase Authentication) ----------
  static const _wrongCredentialCodes = {
    'user-not-found',
    'wrong-password',
    'invalid-credential',
    'invalid-login-credentials',
    'INVALID_LOGIN_CREDENTIALS',
  };

  /// Turns a Firebase error into a message key for tr().
  static String _authError(FirebaseAuthException e) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'An account with this email already exists. Please log in.';
      case 'invalid-email':
        return 'Please enter a valid email';
      case 'weak-password':
        return 'Password must be at least 6 characters';
      case 'network-request-failed':
        return 'No internet connection. Connect to the internet and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a few minutes and try again.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'operation-not-allowed':
        return 'Email login is not turned on in Firebase. Enable Email/Password in the Firebase console.';
      case 'requires-recent-login':
        return 'Please log out and log in again, then try once more.';
    }
    if (_wrongCredentialCodes.contains(e.code)) return 'Wrong email or password';
    return 'Login failed. Please try again.';
  }

  /// Returns null on success, or an error message key.
  Future<String?> signUp({
    required String newName,
    required String newEmail,
    required String password,
  }) async {
    if (!firebaseReady) return 'Online login is not available. Check your internet connection and try again.';
    try {
      final cred = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: newEmail.trim().toLowerCase(), password: password);
      final user = cred.user!;
      await user.updateDisplayName(newName);
      await user.reload();
      try {
        await user.sendEmailVerification();
      } catch (_) {}
      await _finishLogin(FirebaseAuth.instance.currentUser ?? user);
      name = newName;
      await _saveProfile();
      notifyListeners();
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e);
    }
  }

  /// Returns null on success, or an error message key.
  Future<String?> login(String loginEmail, String password) async {
    if (!firebaseReady) return 'Online login is not available. Check your internet connection and try again.';
    try {
      final cred = await FirebaseAuth.instance
          .signInWithEmailAndPassword(email: loginEmail.trim().toLowerCase(), password: password);
      await _finishLogin(cred.user!);
      await _saveProfile();
      return null;
    } on FirebaseAuthException catch (e) {
      return _authError(e);
    }
  }

  Future<void> logout() async {
    if (firebaseReady) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }
    Session.uid = '';
    loggedIn = false;
    userId = null;
    name = null;
    email = null;
    _pinHash = null;
    biometric = false;
    unlocked = false;
    notifyListeners();
  }

  /// Changes the password in Firebase. Null means success.
  Future<String?> changePassword(String current, String newPassword) async {
    if (!firebaseReady || email == null) {
      return 'No internet connection. Connect to the internet and try again.';
    }
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return 'Please log out and log in again, then try once more.';
      await user.reauthenticateWithCredential(EmailAuthProvider.credential(email: email!, password: current));
      await user.updatePassword(newPassword);
      return null;
    } on FirebaseAuthException catch (e) {
      if (_wrongCredentialCodes.contains(e.code)) return 'Current password is wrong';
      return _authError(e);
    }
  }

  /// Sends Firebase's password reset email. The account and its data are not changed.
  Future<String?> sendPasswordReset(String loginEmail) async {
    if (!firebaseReady) return 'Online login is not available. Check your internet connection and try again.';
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: loginEmail.trim().toLowerCase());
      return null;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') return 'No account with this email.';
      return _authError(e);
    }
  }

  Future<void> setName(String value) async {
    if (userId == null) return;
    name = value.trim();
    notifyListeners();
    try {
      await FirebaseAuth.instance.currentUser?.updateDisplayName(name);
    } catch (_) {}
    await _saveProfile();
  }

  // ---------- Theme and language ----------
  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_mode', mode.index);
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    language = code;
    S.urdu = isUrdu;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('language', code);
    notifyListeners();
  }

  // ---------- PIN and fingerprint (per user) ----------
  // The PIN is never stored directly, only its SHA-256 hash.
  String _hash(String pin) =>
      sha256.convert(utf8.encode('finance-assistant:$pin')).toString();

  bool checkPin(String pin) => _pinHash == _hash(pin);

  Future<void> setPin(String pin) async {
    if (userId == null) return;
    _pinHash = _hash(pin);
    unlocked = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pinKey(userId!), _pinHash!);
    notifyListeners();
  }

  Future<void> removePin() async {
    if (userId == null) return;
    _pinHash = null;
    biometric = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_pinKey(userId!));
    await prefs.remove(_bioKey(userId!));
    notifyListeners();
  }

  Future<void> setBiometric(bool value) async {
    if (userId == null) return;
    biometric = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_bioKey(userId!), value);
    notifyListeners();
  }

  /// Called after a successful fingerprint check.
  void unlockWithBiometric() {
    unlocked = true;
    notifyListeners();
  }

  bool unlock(String pin) {
    if (checkPin(pin)) {
      unlocked = true;
      notifyListeners();
      return true;
    }
    return false;
  }

  void lock() {
    if (pinEnabled) {
      unlocked = false;
      notifyListeners();
    }
  }
}
'@ | Set-Content -Encoding utf8 'lib\providers\settings_provider.dart'

New-Item -ItemType Directory -Force 'lib\providers' | Out-Null
@'
import 'package:flutter/foundation.dart';
import '../data/transaction_repository.dart';
import '../models/transaction.dart';

class TransactionProvider extends ChangeNotifier {
  final _repo = TransactionRepository();
  List<TransactionModel> _items = [];
  bool _loading = true;

  List<TransactionModel> get items => _items;
  bool get loading => _loading;

  Future<void> load() async {
    _items = await _repo.getAll();
    _loading = false;
    notifyListeners();
  }

  Future<void> add(TransactionModel t) async {
    await _repo.insert(t);
    await load();
  }

  Future<void> update(TransactionModel t) async {
    await _repo.update(t);
    await load();
  }

  /// Deletes one transaction from the database and refreshes every screen.
  Future<bool> delete(TransactionModel t) async {
    if (t.id == null) return false;
    final removed = await _repo.delete(t.id!);
    await load();
    return removed == 1;
  }

  /// Puts a deleted transaction back (used by Undo).
  Future<void> restore(TransactionModel t) async {
    await _repo.insert(t);
    await load();
  }

  /// Empties the in-memory list (used at log out). The database is not touched.
  void clear() {
    _items = [];
    _loading = true;
    notifyListeners();
  }

  Future<void> clearAll() async {
    await _repo.deleteAll();
    await load();
  }

  // ---------- Summaries ----------
  int get totalIncome =>
      _items.where((t) => t.isIncome).fold(0, (s, t) => s + t.amount);

  int get totalExpense =>
      _items.where((t) => !t.isIncome).fold(0, (s, t) => s + t.amount);

  int get balance => totalIncome - totalExpense;

  List<TransactionModel> get recent => _items.take(5).toList();

  List<TransactionModel> inMonth(DateTime month) => _items
      .where((t) => t.date.year == month.year && t.date.month == month.month)
      .toList();

  int monthIncome(DateTime month) => inMonth(month)
      .where((t) => t.isIncome)
      .fold(0, (s, t) => s + t.amount);

  int monthExpense(DateTime month) => inMonth(month)
      .where((t) => !t.isIncome)
      .fold(0, (s, t) => s + t.amount);

  /// Expense total per category for one month.
  Map<String, int> categoryTotals(DateTime month) {
    final result = <String, int>{};
    for (final t in inMonth(month).where((t) => !t.isIncome)) {
      result[t.category] = (result[t.category] ?? 0) + t.amount;
    }
    return result;
  }

  /// Expense total per day of the month (day number -> amount).
  Map<int, int> dailyTotals(DateTime month) {
    final result = <int, int>{};
    for (final t in inMonth(month).where((t) => !t.isIncome)) {
      result[t.date.day] = (result[t.date.day] ?? 0) + t.amount;
    }
    return result;
  }
}
'@ | Set-Content -Encoding utf8 'lib\providers\transaction_provider.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
import 'package:flutter/material.dart';
import '../core/strings.dart';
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
  final String initialType; // 'expense' or 'income' when adding

  const AddEditTransactionScreen({super.key, this.existing, this.initialType = 'expense'});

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
      _type = widget.initialType;
      _category = _type == 'expense' ? _lastExpenseCategory : _lastIncomeCategory;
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
    String message = _isEdit ? tr('Transaction updated') : tr('Transaction saved');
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
      duration: Duration(seconds: 4),
    ));
    nav.pop();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete transaction?')),
        content: Text(tr('This cannot be undone.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Delete'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final deleted = await context.read<TransactionProvider>().delete(widget.existing!);
    messenger.showSnackBar(SnackBar(
      content: Text(deleted
          ? tr('Transaction deleted')
          : tr('Could not delete this transaction. Please try again.')),
    ));
    if (deleted) nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final amountColor =
        _type == 'expense' ? AppColors.expense : AppColors.income;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? tr('Edit Transaction') : tr('Add Transaction')),
        actions: [
          if (_isEdit)
            IconButton(
              icon: Icon(Icons.delete_outline),
              tooltip: tr('Delete'),
              onPressed: _delete,
            ),
        ],
      ),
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
              onSelectionChanged: (s) => _changeType(s.first),
            ),
            SizedBox(height: 20),
            TextFormField(
              controller: _amountCtrl,
              autofocus: !_isEdit,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(9),
              ],
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: amountColor),
              decoration: InputDecoration(labelText: tr('Amount'), prefixText: 'Rs. '),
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
            SizedBox(height: 12),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.calendar_today),
              title: Text(tr('Date')),
              subtitle: Text(formatDate(_date)),
              trailing: Icon(Icons.edit_calendar),
              onTap: _pickDate,
            ),
            SizedBox(height: 8),
            TextFormField(
              controller: _noteCtrl,
              maxLength: 60,
              decoration: InputDecoration(labelText: tr('Note (optional)')),
            ),
            SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
              icon: Icon(Icons.check),
              label: Text(_isEdit ? tr('Update') : tr('Save')),
            ),
          ],
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\screens\add_edit_transaction_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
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
'@ | Set-Content -Encoding utf8 'lib\screens\add_recurring_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../providers/budget_provider.dart';
import '../providers/insights_provider.dart';
import '../providers/transaction_provider.dart';
import 'ask_ai_screen.dart';

class AiInsightsScreen extends StatelessWidget {
  const AiInsightsScreen({super.key});

  static Map<String, List<String>> _parse(String text) {
    const headings = {
      'overview': 'Overview',
      'what i noticed': 'What I noticed',
      'what to do next': 'What to do next',
    };
    final result = <String, List<String>>{};
    String? current;
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      final clean = line
          .replaceAll(RegExp(r'[#*:]'), '')
          .replaceFirst(RegExp(r'^\d+\.\s*'), '')
          .trim()
          .toLowerCase();
      if (headings.containsKey(clean)) {
        final h = headings[clean]!;
        current = h;
        result[h] = [];
        continue;
      }
      if (line.isEmpty || current == null) continue;
      result[current]!.add(line.replaceFirst(RegExp(r'^(\d+\.|[-*])\s*'), ''));
    }
    return result;
  }

  List<Widget> _resultCards(String text) {
    final sections = _parse(text);
    if (sections.isEmpty) {
      return [
        Card(child: Padding(padding: EdgeInsets.all(16), child: SelectableText(text))),
      ];
    }
    const icons = {
      'Overview': Icons.insights,
      'What I noticed': Icons.visibility_outlined,
      'What to do next': Icons.checklist,
    };
    return sections.entries.map((e) {
      return Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icons[e.key], color: AppColors.primary),
                  SizedBox(width: 8),
                  Text(tr(e.key), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ],
              ),
              SizedBox(height: 8),
              for (final line in e.value)
                Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Text(e.key == 'Overview' ? line : '• $line'),
                ),
            ],
          ),
        ),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final ins = context.watch<InsightsProvider>();
    final tx = context.watch<TransactionProvider>();
    final budgets = context.watch<BudgetProvider>();
    final tips = ins.ruleTips(tx, budgets);
    final hasData = tx.monthExpense(DateTime.now()) > 0;

    return Scaffold(
      appBar: AppBar(title: Text(tr('AI Insights'))),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          Text(tr("Get personal advice based on this month's spending.")),
          SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_outline, size: 14, color: Colors.grey.shade600),
              SizedBox(width: 4),
              Expanded(
                child: Text(
                  tr('Only a short summary (totals by category) is sent. Your notes and single transactions never leave the phone.'),
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
              ),
            ],
          ),
          SizedBox(height: 12),

          // Offline tips
          Card(
            color: context.softBg,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.lightbulb_outline, color: context.strongText),
                      SizedBox(width: 8),
                      Text(tr('Quick tips'), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  SizedBox(height: 8),
                  for (final t in tips)
                    Padding(
                      padding: EdgeInsets.only(bottom: 6),
                      child: Text('• $t'),
                    ),
                ],
              ),
            ),
          ),
          SizedBox(height: 16),

          FilledButton.icon(
            onPressed: (!hasData || ins.loading) ? null : () => ins.generate(tx, budgets),
            style: FilledButton.styleFrom(minimumSize: Size.fromHeight(52)),
            icon: Icon(Icons.auto_awesome),
            label: Text(ins.result == null ? tr('Generate AI insights') : tr('Refresh AI insights')),
          ),
          SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => AskAiScreen())),
            style: OutlinedButton.styleFrom(minimumSize: Size.fromHeight(50)),
            icon: Icon(Icons.chat_outlined),
            label: Text(tr('Ask AI a question')),
          ),

          if (ins.loading)
            Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text(tr('Analysing your spending...')),
                ],
              ),
            ),

          if (ins.error != null && !ins.loading)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              margin: EdgeInsets.only(top: 16),
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.wifi_off, color: AppColors.expense),
                        SizedBox(width: 8),
                        Expanded(child: Text(tr(ins.error!))),
                      ],
                    ),
                    SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () => ins.generate(tx, budgets),
                        icon: Icon(Icons.refresh),
                        label: Text(tr('Retry')),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          if (ins.result != null && !ins.loading) ...[
            SizedBox(height: 16),
            if (ins.generatedAt != null)
              Text(
                '${ins.fromCache ? tr('Saved result from') : tr('Updated')} '
                '${DateFormat('d MMM, h:mm a').format(ins.generatedAt!)}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
            SizedBox(height: 4),
            ..._resultCards(ins.result!),
          ],

          SizedBox(height: 16),
          Text(
            tr('This is general guidance, not professional financial advice.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\screens\ai_insights_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/strings.dart';
import '../providers/budget_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/report_service.dart';
import '../widgets/app_drawer.dart';
import '../widgets/month_calendar.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  int? _selectedDay;

  bool get _isCurrentMonth {
    final n = DateTime.now();
    return _month.year == n.year && _month.month == n.month;
  }

  void _shift(int delta) => setState(() {
        _month = DateTime(_month.year, _month.month + delta);
        _selectedDay = null;
      });

  Widget _statCard(String label, int amount, List<Color> colors, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Colors.white, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(tr(label),
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(formatMoney(amount),
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final totals = tx.categoryTotals(_month);
    final total = totals.values.fold(0, (a, b) => a + b);
    final income = tx.monthIncome(_month);
    final prevMonth = DateTime(_month.year, _month.month - 1);
    final prevTotal = tx.monthExpense(prevMonth);
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final daily = tx.dailyTotals(_month);
    final day = _selectedDay ?? (_isCurrentMonth ? DateTime.now().day : null);

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        title: Text(tr('Analytics')),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            tooltip: tr('Monthly PDF report'),
            onPressed: tx.inMonth(_month).isEmpty
                ? null
                : () => ReportService.shareMonthlyPdf(
                      month: _month,
                      tx: tx,
                      budgets: context.read<BudgetProvider>(),
                      name: context.read<SettingsProvider>().name,
                    ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
        children: [
          // Calendar card with month selector
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(monthLabel(_month),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_left),
                        tooltip: tr('Previous month'),
                        onPressed: () => _shift(-1),
                      ),
                      IconButton(
                        icon: const Icon(Icons.chevron_right),
                        tooltip: tr('Next month'),
                        onPressed: _isCurrentMonth ? null : () => _shift(1),
                      ),
                    ],
                  ),
                  MonthCalendar(
                    month: _month,
                    daily: daily,
                    selectedDay: day,
                    onSelect: (d) => setState(() => _selectedDay = d),
                  ),
                  if (day != null) ...[
                    const Divider(),
                    Text(
                      (daily[day] ?? 0) > 0
                          ? tr('{0}: spent {1}', [formatDate(DateTime(_month.year, _month.month, day)), formatMoney(daily[day]!)])
                          : tr('{0}: no spending', [formatDate(DateTime(_month.year, _month.month, day))]),
                      style: TextStyle(fontWeight: FontWeight.w600, color: context.strongText),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Income and expense cards
          Row(
            children: [
              _statCard('Total income', income, const [AppColors.primary, AppColors.dark], Icons.account_balance_wallet_outlined),
              const SizedBox(width: 12),
              _statCard('Total expense', total, const [AppColors.accent, Color(0xFFFF9F68)], Icons.shopping_bag_outlined),
            ],
          ),
          const SizedBox(height: 12),

          // Income vs expenses for the last 6 months (always shown)
          _IncomeExpenseChart(tx: tx, endMonth: _month),
          const SizedBox(height: 12),

          // Expenses per category with budget limits (empty message if none)
          _CategoryBars(totals: totals, limits: context.watch<BudgetProvider>().limits),
          const SizedBox(height: 12),

          if (total > 0) ...[
            // Donut chart with legend
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Spending breakdown'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 6),
                    _ChangeText(current: total, previous: prevTotal, prevLabel: monthLabel(prevMonth)),
                    const SizedBox(height: 4),
                    Text(
                      tr('Top category: {0} ({1}% of spending)',
                          [trCat(sorted.first.key), (sorted.first.value / total * 100).round()]),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 210,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          PieChart(
                            PieChartData(
                              sectionsSpace: 3,
                              centerSpaceRadius: 58,
                              sections: sorted.map((e) {
                                final pct = e.value / total * 100;
                                return PieChartSectionData(
                                  value: e.value.toDouble(),
                                  color: categoryInfo(e.key).color,
                                  radius: 34,
                                  title: pct >= 7 ? '${pct.round()}%' : '',
                                  titleStyle: const TextStyle(
                                      color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                );
                              }).toList(),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(tr('Spent'), style: const TextStyle(fontSize: 12)),
                              Text(formatMoney(total),
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in sorted)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: categoryInfo(e.key).color.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(categoryInfo(e.key).icon, size: 16, color: categoryInfo(e.key).color),
                                const SizedBox(width: 6),
                                Text('${trCat(e.key)}  ${(e.value / total * 100).round()}%',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: categoryInfo(e.key).color)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Bar chart
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Spending per day'),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 16),
                    SizedBox(height: 180, child: _DailyBarChart(month: _month, daily: daily)),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChangeText extends StatelessWidget {
  final int current;
  final int previous;
  final String prevLabel;
  const _ChangeText({required this.current, required this.previous, required this.prevLabel});

  @override
  Widget build(BuildContext context) {
    if (previous == 0) {
      return Text(tr('No spending recorded in {0}', [prevLabel]), style: const TextStyle(fontSize: 12));
    }
    final change = (current - previous) / previous * 100;
    final up = change >= 0;
    final color = up ? AppColors.expense : AppColors.income;
    return Row(
      children: [
        Icon(up ? Icons.trending_up : Icons.trending_down, color: color, size: 18),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            up
                ? tr('{0}% more than {1}', [change.abs().round(), prevLabel])
                : tr('{0}% less than {1}', [change.abs().round(), prevLabel]),
            style: TextStyle(color: color, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class _DailyBarChart extends StatelessWidget {
  final DateTime month;
  final Map<int, int> daily;
  const _DailyBarChart({required this.month, required this.daily});

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final maxValue = daily.values.isEmpty ? 0 : daily.values.reduce((a, b) => a > b ? a : b);

    return BarChart(
      BarChartData(
        maxY: maxValue == 0 ? 1 : maxValue * 1.2,
        gridData: FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (value, meta) {
                final d = value.toInt();
                if (d == 1 || d % 5 == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('$d', style: const TextStyle(fontSize: 10)),
                  );
                }
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
              '${tr('Day {0}', [group.x])}\n${formatMoney(rod.toY.toInt())}',
              const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        ),
        barGroups: [
          for (var d = 1; d <= daysInMonth; d++)
            BarChartGroupData(
              x: d,
              barRods: [
                BarChartRodData(
                  toY: (daily[d] ?? 0).toDouble(),
                  color: AppColors.expense,
                  width: 7,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
        ],
      ),
    );
  }
}


/// Grouped bar chart: income (green) and expenses (red) for 6 months ending at [endMonth].
class _IncomeExpenseChart extends StatelessWidget {
  final TransactionProvider tx;
  final DateTime endMonth;
  const _IncomeExpenseChart({required this.tx, required this.endMonth});

  @override
  Widget build(BuildContext context) {
    final months = [for (var i = 5; i >= 0; i--) DateTime(endMonth.year, endMonth.month - i)];
    final income = [for (final m in months) tx.monthIncome(m)];
    final expense = [for (final m in months) tx.monthExpense(m)];
    final maxValue = [...income, ...expense].fold(0, (a, b) => a > b ? a : b);

    Widget legend(Color c, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 4),
            Text(tr(label), style: const TextStyle(fontSize: 12)),
          ],
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(tr('Income vs expenses'),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                legend(AppColors.income, 'Income'),
                const SizedBox(width: 10),
                legend(AppColors.expense, 'Expenses'),
              ],
            ),
            const SizedBox(height: 4),
            Text(tr('Last 6 months'), style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            const SizedBox(height: 16),
            if (maxValue == 0)
              SizedBox(
                height: 120,
                child: Center(
                  child: Text(tr('No income or expenses in these months yet.'),
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600)),
                ),
              )
            else
              SizedBox(
                height: 200,
                child: BarChart(
                  BarChartData(
                    maxY: maxValue * 1.2,
                    alignment: BarChartAlignment.spaceAround,
                    gridData: FlGridData(show: true, drawVerticalLine: false),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          getTitlesWidget: (value, meta) {
                            final i = value.toInt();
                            if (i < 0 || i >= months.length) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(shortMonth(months[i]), style: const TextStyle(fontSize: 11)),
                            );
                          },
                        ),
                      ),
                    ),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipItem: (group, groupIndex, rod, rodIndex) => BarTooltipItem(
                          '${rodIndex == 0 ? tr('Income') : tr('Expenses')}\n${formatMoney(rod.toY.toInt())}',
                          const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < months.length; i++)
                        BarChartGroupData(
                          x: i,
                          barsSpace: 4,
                          barRods: [
                            BarChartRodData(
                              toY: income[i].toDouble(),
                              color: AppColors.income,
                              width: 12,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            BarChartRodData(
                              toY: expense[i].toDouble(),
                              color: AppColors.expense,
                              width: 12,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Horizontal bars: one per expense category, with amount and budget limit.
class _CategoryBars extends StatelessWidget {
  final Map<String, int> totals;
  final Map<String, int> limits;
  const _CategoryBars({required this.totals, required this.limits});

  @override
  Widget build(BuildContext context) {
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final maxValue = sorted.isEmpty ? 0 : sorted.first.value;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Expenses by category'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),
            if (sorted.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(tr('No expenses in this month yet.'),
                      style: TextStyle(color: Colors.grey.shade600)),
                ),
              )
            else
              for (final e in sorted)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(categoryInfo(e.key).icon, size: 18, color: categoryInfo(e.key).color),
                          const SizedBox(width: 6),
                          Expanded(child: Text(trCat(e.key), style: const TextStyle(fontWeight: FontWeight.w600))),
                          Text(formatMoney(e.value), style: const TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      LayoutBuilder(
                        builder: (context, box) {
                          final fraction = maxValue == 0 ? 0.0 : e.value / maxValue;
                          return Stack(
                            children: [
                              Container(
                                height: 12,
                                width: box.maxWidth,
                                decoration: BoxDecoration(
                                  color: categoryInfo(e.key).color.withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                              Container(
                                height: 12,
                                width: box.maxWidth * fraction,
                                decoration: BoxDecoration(
                                  color: categoryInfo(e.key).color,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      if (limits[e.key] != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            e.value > limits[e.key]!
                                ? tr('Limit {0} | Over by {1}', [formatMoney(limits[e.key]!), formatMoney(e.value - limits[e.key]!)])
                                : tr('Limit {0} | {1} left', [formatMoney(limits[e.key]!), formatMoney(limits[e.key]! - e.value)]),
                            style: TextStyle(
                              fontSize: 12,
                              color: e.value > limits[e.key]! ? AppColors.expense : Colors.grey.shade600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\screens\analytics_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../providers/budget_provider.dart';
import '../providers/insights_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/ai_service.dart';

class AskAiScreen extends StatefulWidget {
  final String? initialQuestion; // sent automatically when the screen opens

  const AskAiScreen({super.key, this.initialQuestion});

  @override
  State<AskAiScreen> createState() => _AskAiScreenState();
}

class _AskAiScreenState extends State<AskAiScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final _ai = AiService();
  final List<({String role, String text})> _messages = [];
  bool _loading = false;
  String? _error; // shown as a red bubble with Retry
  String? _failedQuestion;

  static const _suggestions = [
    'Where am I spending the most?',
    'How can I save Rs. 5,000 this month?',
    'Am I on track with my budgets?',
    'Compare this month with last month',
  ];

  @override
  void initState() {
    super.initState();
    final q = widget.initialQuestion;
    if (q != null && q.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(q));
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send(String text) async {
    final q = text.trim();
    if (q.isEmpty || _loading) return;

    final tx = context.read<TransactionProvider>();
    final budgets = context.read<BudgetProvider>();
    final ins = context.read<InsightsProvider>();
    setState(() {
      _messages.add((role: 'user', text: q));
      _loading = true;
      _error = null;
      _failedQuestion = null;
    });
    _ctrl.clear();
    _scrollDown();

    try {
      // last 9 messages: always starts with a user message
      final recent = _messages.length > 9
          ? _messages.sublist(_messages.length - 9)
          : _messages;
      final answer = await _ai.ask(
        ins.buildSummary(tx, budgets),
        [for (final m in recent) {'role': m.role, 'content': m.text}],
      );
      if (!mounted) return;
      setState(() => _messages.add((role: 'assistant', text: answer)));
    } catch (e) {
      if (!mounted) return;
      // Keep the question visible with an error and a Retry button
      setState(() {
        _messages.removeLast();
        _failedQuestion = q;
        _error = e is AiException
            ? tr(e.message)
            : tr('Could not reach the AI. Check your internet and try again.');
      });
    } finally {
      if (mounted) setState(() => _loading = false);
      _scrollDown();
    }
  }

  Widget _bubble(({String role, String text}) m) {
    final isUser = m.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        margin: EdgeInsets.symmetric(vertical: 4),
        padding: EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isUser ? AppColors.primary : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
            bottomLeft: Radius.circular(isUser ? 16 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 16),
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4, offset: Offset(0, 2)),
          ],
        ),
        child: SelectableText(
          m.text,
          style: TextStyle(color: isUser ? Colors.white : Theme.of(context).colorScheme.onSurface, height: 1.4),
        ),
      ),
    );
  }

  Widget _intro() {
    return ListView(
      padding: EdgeInsets.all(24),
      children: [
        SizedBox(height: 24),
        CircleAvatar(
          radius: 36,
          backgroundColor: context.softBg,
          child: Icon(Icons.auto_awesome, color: AppColors.primary, size: 34),
        ),
        SizedBox(height: 16),
        Text(tr('Ask anything about your spending'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: context.strongText)),
        SizedBox(height: 8),
        Text(tr('Answers are based on your monthly totals. Notes and single transactions are never sent.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        SizedBox(height: 24),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final s in _suggestions)
              ActionChip(
                avatar: Icon(Icons.chat_bubble_outline, size: 16),
                label: Text(tr(s)),
                onPressed: () => _send(tr(s)),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Ask AI')),
        actions: [
          if (_messages.isNotEmpty)
            IconButton(
              icon: Icon(Icons.refresh),
              tooltip: tr('New chat'),
              onPressed: _loading ? null : () => setState(_messages.clear),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: (_messages.isEmpty && _failedQuestion == null && !_loading)
                ? _intro()
                : ListView(
                    controller: _scroll,
                    padding: EdgeInsets.all(16),
                    children: [
                      for (final m in _messages) _bubble(m),
                      if (_failedQuestion != null) _bubble((role: 'user', text: _failedQuestion!)),
                      if (_error != null && !_loading)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.all(12),
                            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(Icons.error_outline, color: Theme.of(context).colorScheme.onErrorContainer),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(_error!,
                                          style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer)),
                                    ),
                                  ],
                                ),
                                Align(
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: TextButton.icon(
                                    onPressed: () {
                                      final q = _failedQuestion;
                                      setState(() {
                                        _failedQuestion = null;
                                        _error = null;
                                      });
                                      if (q != null) _send(q);
                                    },
                                    icon: const Icon(Icons.refresh),
                                    label: Text(tr('Retry')),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (_loading)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                                SizedBox(width: 10),
                                Text(tr('Thinking...')),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: tr('Ask a question...'),
                        isDense: true,
                      ),
                    ),
                  ),
                  SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _loading ? null : () => _send(_ctrl.text),
                    icon: Icon(Icons.send),
                    tooltip: tr('Send'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\screens\ask_ai_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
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
                            child: Text(tr('Your account and data are stored securely in Firebase.'),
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
    final error = await context.read<SettingsProvider>().login(_email.text, _password.text);
    if (error != null && mounted) {
      setState(() {
        _busy = false;
        _error = tr(error);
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
      messenger.showSnackBar(SnackBar(content: Text(tr('After changing your password from the email, log in here with the new password.'))));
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
/// Sends Firebase's password reset email. Only the password changes;
/// the account and all its data stay the same.
class ForgotPasswordScreen extends StatefulWidget {
  final String initialEmail;
  const ForgotPasswordScreen({super.key, this.initialEmail = ''});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _email;
  String? _error;
  bool _busy = false;
  bool _sent = false;

  @override
  void initState() {
    super.initState();
    _email = TextEditingController(text: widget.initialEmail);
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await context.read<SettingsProvider>().sendPasswordReset(_email.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (error == null) {
        _sent = true;
      } else {
        _error = tr(error);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return _AuthLayout(
      title: tr('Reset password'),
      subtitle: tr('Your account and all your data will be kept.'),
      showBack: true,
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_sent) ...[
              Text(tr("Enter your email and we will send you a link to choose a new password.")),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _send(),
                decoration: InputDecoration(labelText: tr('Email'), prefixIcon: const Icon(Icons.email_outlined)),
                validator: validateEmail,
              ),
            ] else ...[
              const Icon(Icons.mark_email_read_outlined, size: 56, color: AppColors.income),
              const SizedBox(height: 12),
              Text(
                tr('We sent a password reset link to {0}.', [_email.text.trim()]),
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                tr('Open the email, choose a new password, then come back and log in. Check your spam folder if you do not see it.'),
                textAlign: TextAlign.center,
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
              onPressed: _busy
                  ? null
                  : (_sent ? () => Navigator.pop(context, _email.text.trim().toLowerCase()) : _send),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              child: Text(_sent ? tr('Back to log in') : tr('Send reset link')),
            ),
          ],
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\screens\auth_screens.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
import 'package:flutter/material.dart';
import '../core/strings.dart';
import '../widgets/app_drawer.dart';
import '../widgets/budget_alerts_card.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../providers/budget_provider.dart';
import '../providers/transaction_provider.dart';

class BudgetScreen extends StatelessWidget {
  const BudgetScreen({super.key});

  Color _colorFor(double usage) {
    if (usage >= 1) return AppColors.expense;
    if (usage >= 0.8) return AppColors.warning;
    return AppColors.income;
  }

  Future<void> _editLimit(BuildContext context, String category, int? current) async {
    final budgets = context.read<BudgetProvider>();
    final ctrl = TextEditingController(text: current?.toString() ?? '');
    final action = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('{0} budget', [trCat(category)])),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(9),
          ],
          decoration: InputDecoration(labelText: tr('Monthly limit'), prefixText: 'Rs. '),
        ),
        actions: [
          if (current != null)
            TextButton(onPressed: () => Navigator.pop(c, 'remove'), child: Text(tr('Remove'))),
          TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, 'save'), child: Text(tr('Save'))),
        ],
      ),
    );
    if (action == 'save') {
      final v = int.tryParse(ctrl.text);
      if (v != null && v > 0) await budgets.setLimit(category, v);
    } else if (action == 'remove') {
      await budgets.remove(category);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final budgets = context.watch<BudgetProvider>();
    final now = DateTime.now();
    final spentMap = tx.categoryTotals(now);

    final totalLimit = budgets.limits.values.fold(0, (a, b) => a + b);
    final totalSpentBudgeted = budgets.limits.keys.fold(0, (s, c) => s + (spentMap[c] ?? 0));

    return Scaffold(
      drawer: AppDrawer(),
      appBar: AppBar(title: Text(tr('Budget'))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 90),
        children: [
          BudgetAlertsCard(),
          Card(
            color: context.softBg,
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(monthLabel(now), style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text(
                    totalLimit == 0
                        ? tr('Tap a category to set a monthly limit. You will get an alert at 80% and 100%.')
                        : tr('Spent {0} of {1} budgeted', [formatMoney(totalSpentBudgeted), formatMoney(totalLimit)]),
                  ),
                  if (totalLimit > 0) ...[
                    SizedBox(height: 8),
                    LinearProgressIndicator(
                      value: (totalSpentBudgeted / totalLimit).clamp(0, 1).toDouble(),
                      color: _colorFor(totalSpentBudgeted / totalLimit),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(height: 8),
          for (final c in expenseCategories)
            _BudgetRow(
              info: c,
              spent: spentMap[c.name] ?? 0,
              limit: budgets.limitFor(c.name),
              colorFor: _colorFor,
              onTap: () => _editLimit(context, c.name, budgets.limitFor(c.name)),
            ),
        ],
      ),
    );
  }
}

class _BudgetRow extends StatelessWidget {
  final CategoryInfo info;
  final int spent;
  final int? limit;
  final Color Function(double) colorFor;
  final VoidCallback onTap;

  _BudgetRow({
    required this.info,
    required this.spent,
    required this.limit,
    required this.colorFor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l = limit;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: info.color.withValues(alpha: 0.15),
                    child: Icon(info.icon, color: info.color, size: 20),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(trCat(info.name), style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                  if (l == null)
                    TextButton(onPressed: onTap, child: Text(tr('Set limit')))
                  else
                    Text(
                      '${(spent / l * 100).round()}%',
                      style: TextStyle(fontWeight: FontWeight.bold, color: colorFor(spent / l)),
                    ),
                ],
              ),
              if (l == null)
                Padding(
                  padding: EdgeInsets.only(top: 4, left: 48),
                  child: Text(tr('Spent {0} this month - no limit set', [formatMoney(spent)]),
                      style: TextStyle(fontSize: 12)),
                )
              else ...[
                SizedBox(height: 10),
                LinearProgressIndicator(
                  value: (spent / l).clamp(0, 1).toDouble(),
                  color: colorFor(spent / l),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                ),
                SizedBox(height: 6),
                Row(
                  children: [
                    Text(tr('{0} of {1}', [formatMoney(spent), formatMoney(l)]),
                        style: TextStyle(fontSize: 12)),
                    Spacer(),
                    Text(
                      spent <= l
                          ? tr('{0} left', [formatMoney(l - spent)])
                          : tr('Over by {0}', [formatMoney(spent - l)]),
                      style: TextStyle(fontSize: 12, color: colorFor(spent / l)),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\screens\budget_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../models/goal.dart';
import '../providers/goals_provider.dart';
import '../widgets/empty_state.dart';

class GoalsScreen extends StatelessWidget {
  const GoalsScreen({super.key});

  static final _digits = [
    FilteringTextInputFormatter.digitsOnly,
    LengthLimitingTextInputFormatter(9),
  ];

  Future<void> _newGoal(BuildContext context) async {
    final goals = context.read<GoalsProvider>();
    final nameCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('New savings goal')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: tr('Goal name (e.g. New laptop)')),
            ),
            SizedBox(height: 12),
            TextField(
              controller: targetCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: _digits,
              decoration: InputDecoration(labelText: tr('Target amount'), prefixText: 'Rs. '),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Create'))),
        ],
      ),
    );
    final target = int.tryParse(targetCtrl.text) ?? 0;
    if (ok == true && nameCtrl.text.trim().isNotEmpty && target > 0) {
      await goals.add(nameCtrl.text, target);
    }
  }

  Future<void> _changeMoney(BuildContext context, Goal g) async {
    final goals = context.read<GoalsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ctrl = TextEditingController();
    final action = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(g.name),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: _digits,
          decoration: InputDecoration(labelText: tr('Amount'), prefixText: 'Rs. '),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, 'withdraw'), child: Text(tr('Withdraw'))),
          FilledButton(onPressed: () => Navigator.pop(c, 'add'), child: Text(tr('Add money'))),
        ],
      ),
    );
    final amount = int.tryParse(ctrl.text) ?? 0;
    if (amount <= 0 || action == null) return;
    final wasReached = g.reached;
    await goals.changeSaved(g, action == 'add' ? amount : -amount);
    if (action == 'add' && !wasReached && g.saved + amount >= g.target) {
      messenger.showSnackBar(SnackBar(
        backgroundColor: AppColors.income,
        content: Text(tr('Congratulations! You reached your goal "{0}"', [g.name])),
      ));
    }
  }

  Future<void> _delete(BuildContext context, Goal g) async {
    final goals = context.read<GoalsProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Delete this goal?')),
        content: Text(tr('"{0}" and its progress will be removed.', [g.name])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Delete'))),
        ],
      ),
    );
    if (ok == true) await goals.remove(g);
  }

  @override
  Widget build(BuildContext context) {
    final goals = context.watch<GoalsProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(tr('Savings goals'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _newGoal(context),
        icon: Icon(Icons.flag),
        label: Text(tr('New goal')),
      ),
      body: goals.goals.isEmpty
          ? EmptyState(
              icon: Icons.flag_outlined,
              message: tr('No savings goals yet.\nCreate one, like "New laptop" or "Eid shopping".'),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                Card(
                  color: context.softBg,
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(tr('Total saved for goals: {0}', [formatMoney(goals.totalSaved)]),
                        style: TextStyle(fontWeight: FontWeight.bold, color: context.strongText)),
                  ),
                ),
                SizedBox(height: 8),
                for (final g in goals.goals)
                  Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(g.reached ? Icons.emoji_events : Icons.flag,
                                  color: g.reached ? AppColors.warning : AppColors.primary),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(g.name,
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              ),
                              Text('${(g.progress * 100).round()}%',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                              IconButton(
                                icon: Icon(Icons.delete_outline),
                                tooltip: tr('Delete goal'),
                                onPressed: () => _delete(context, g),
                              ),
                            ],
                          ),
                          LinearProgressIndicator(
                            value: g.progress,
                            minHeight: 10,
                            color: g.reached ? AppColors.income : AppColors.primary,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          SizedBox(height: 8),
                          Row(
                            children: [
                              Text(tr('{0} of {1}', [formatMoney(g.saved), formatMoney(g.target)]),
                                  style: TextStyle(fontSize: 13)),
                              Spacer(),
                              Text(
                                g.reached ? tr('Goal reached!') : tr('{0} to go', [formatMoney(g.remaining)]),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: g.reached ? AppColors.income : Colors.grey.shade700,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8),
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.tonalIcon(
                              onPressed: () => _changeMoney(context, g),
                              icon: Icon(Icons.savings_outlined),
                              label: Text(tr('Add / withdraw')),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\screens\goals_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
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
'@ | Set-Content -Encoding utf8 'lib\screens\history_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/strings.dart';
import '../providers/budget_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/app_drawer.dart';
import '../widgets/budget_alerts_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/goals_summary_card.dart';
import '../widgets/transaction_tile.dart';
import 'add_edit_transaction_screen.dart';
import 'goals_screen.dart';
import 'main_shell.dart';
import 'recurring_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return tr('Good morning');
    if (h < 17) return tr('Good afternoon');
    return tr('Good evening');
  }

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final budgets = context.watch<BudgetProvider>();
    final name = context.watch<SettingsProvider>().name ?? '';
    final now = DateTime.now();
    final monthIncome = tx.monthIncome(now);
    final monthExpense = tx.monthExpense(now);
    final totalBudget = budgets.limits.values.fold(0, (a, b) => a + b);

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(_greeting(), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
                const SizedBox(width: 6),
                Icon(now.hour < 17 ? Icons.wb_sunny_rounded : Icons.nights_stay_rounded,
                    color: const Color(0xFFFFB300), size: 20),
              ],
            ),
            Text('${tr('Today')}, ${formatDate(now)}',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
              child: CircleAvatar(
                radius: 20,
                backgroundColor: context.softBg,
                child: Text(
                  name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                  style: TextStyle(color: context.strongText, fontWeight: FontWeight.bold, fontSize: 18),
                ),
              ),
            ),
          ),
        ],
      ),
      body: tx.loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _BalanceCard(
                  balance: tx.balance,
                  income: monthIncome,
                  expense: monthExpense,
                  name: name,
                  month: monthLabel(now),
                ),
                const SizedBox(height: 14),
                const _QuickActions(),
                const SizedBox(height: 12),
                const BudgetAlertsCard(),
                if (totalBudget > 0) ...[
                  const SizedBox(height: 12),
                  _BudgetLeftCard(spent: monthExpense, total: totalBudget),
                ],
                if (monthExpense > 0) ...[
                  const SizedBox(height: 12),
                  _SpendingBreakdown(totals: tx.categoryTotals(now), total: monthExpense),
                ],
                const SizedBox(height: 12),
                const GoalsSummaryCard(),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(tr('Recent transactions'),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                    const Spacer(),
                    if (tx.items.isNotEmpty)
                      TextButton(
                        onPressed: () => MainShell.tab.value = 1,
                        style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [Text(tr('View all')), const Icon(Icons.chevron_right, size: 18)],
                        ),
                      ),
                  ],
                ),
                if (tx.items.isEmpty)
                  EmptyState(
                    icon: Icons.receipt_long,
                    message: tr('No transactions yet.\nAdd your first one.'),
                    buttonText: tr('Add transaction'),
                    onPressed: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const AddEditTransactionScreen())),
                  )
                else
                  Card(
                    child: Column(
                      children: tx.recent
                          .map((t) => TransactionTile(
                                t: t,
                                onTap: () => Navigator.push(context,
                                    MaterialPageRoute(builder: (_) => AddEditTransactionScreen(existing: t))),
                              ))
                          .toList(),
                    ),
                  ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline, size: 14, color: Colors.grey.shade600),
                    const SizedBox(width: 4),
                    Text(tr('Your data is saved securely in the cloud.'),
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                  ],
                ),
                const SizedBox(height: 90), // space for the bottom bar
              ],
            ),
    );
  }
}

/// Bank-card style balance card.
class _BalanceCard extends StatelessWidget {
  final int balance;
  final int income;
  final int expense;
  final String name;
  final String month;
  const _BalanceCard({
    required this.balance,
    required this.income,
    required this.expense,
    required this.name,
    required this.month,
  });

  Widget _mini(IconData icon, String label, String value) {
    return Expanded(
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: Colors.white24,
            child: Icon(icon, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(value,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.blue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(tr('Available Balance'), style: const TextStyle(color: Colors.white70)),
              const Spacer(),
              const Icon(Icons.credit_card, color: Color(0xFFFFD54F), size: 28),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(formatMoney(balance),
                style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _mini(Icons.arrow_downward, tr('Income'), formatMoney(income)),
              const SizedBox(width: 12),
              _mini(Icons.arrow_upward, tr('Expenses'), formatMoney(expense)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Card Holder'), style: const TextStyle(color: Colors.white60, fontSize: 11)),
                    Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
              Text(month, style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Row of pill buttons for common actions.
class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    void open(Widget page) =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => page));

    Widget chip(IconData icon, String label, VoidCallback onTap) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: ActionChip(
            avatar: Icon(icon, size: 18, color: AppColors.accent),
            label: Text(tr(label)),
            onPressed: onTap,
            shape: StadiumBorder(side: BorderSide(color: Colors.grey.shade300)),
          ),
        );

    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip(Icons.remove_circle_outline, 'Add expense', () => open(const AddEditTransactionScreen())),
          chip(Icons.add_circle_outline, 'Add income',
              () => open(const AddEditTransactionScreen(initialType: 'income'))),
          chip(Icons.savings_outlined, 'Budget', () => MainShell.tab.value = 3),
          chip(Icons.flag_outlined, 'Savings goals', () => open(const GoalsScreen())),
          chip(Icons.autorenew, 'Recurring transactions', () => open(const RecurringScreen())),
        ],
      ),
    );
  }
}

class _BudgetLeftCard extends StatelessWidget {
  final int spent;
  final int total;
  const _BudgetLeftCard({required this.spent, required this.total});

  @override
  Widget build(BuildContext context) {
    final usage = spent / total;
    final left = total - spent;
    final color = usage >= 1
        ? AppColors.expense
        : usage >= 0.8
            ? AppColors.warning
            : AppColors.income;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              left >= 0
                  ? tr('Budget left this month: {0}', [formatMoney(left)])
                  : tr('Over budget by {0}', [formatMoney(-left)]),
              style: TextStyle(fontWeight: FontWeight.bold, color: color),
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: usage.clamp(0, 1).toDouble(),
              color: color,
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
            ),
            const SizedBox(height: 4),
            Text(tr('{0} of {1}', [formatMoney(spent), formatMoney(total)]),
                style: const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

/// Category list with amounts next to a small pie chart.
class _SpendingBreakdown extends StatelessWidget {
  final Map<String, int> totals;
  final int total;
  const _SpendingBreakdown({required this.totals, required this.total});

  @override
  Widget build(BuildContext context) {
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final grey = TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.bold);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('Spending breakdown'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      Row(children: [
                        Expanded(child: Text(tr('Label'), style: grey)),
                        Text(tr('Amount'), style: grey),
                      ]),
                      const Divider(height: 12),
                      for (final e in sorted.take(6))
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                    color: categoryInfo(e.key).color, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(trCat(e.key),
                                    style: const TextStyle(fontSize: 13),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis),
                              ),
                              Text(formatMoney(e.value),
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 120,
                  height: 120,
                  child: PieChart(
                    PieChartData(
                      sectionsSpace: 2,
                      centerSpaceRadius: 22,
                      sections: [
                        for (final e in sorted)
                          PieChartSectionData(
                            value: e.value.toDouble(),
                            color: categoryInfo(e.key).color,
                            radius: 36,
                            showTitle: false,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\screens\home_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/strings.dart';
import '../providers/budget_provider.dart';
import '../providers/goals_provider.dart';
import '../providers/insights_provider.dart';
import '../providers/recurring_provider.dart';
import '../providers/transaction_provider.dart';
import '../widgets/ai_assistant_bubble.dart';
import 'add_edit_transaction_screen.dart';
import 'analytics_screen.dart';
import 'budget_screen.dart';
import 'history_screen.dart';
import 'home_screen.dart';

class MainShell extends StatefulWidget {
  /// Current tab; the bottom bar and the side menu both change it.
  static final tab = ValueNotifier<int>(0);

  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  static const _screens = [
    HomeScreen(),
    HistoryScreen(),
    AnalyticsScreen(),
    BudgetScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _index = MainShell.tab.value;
    MainShell.tab.addListener(_onTabChanged);
    // Load this user's data, then add any recurring transactions that are due
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadUserData());
  }

  void _onTabChanged() {
    if (mounted) setState(() => _index = MainShell.tab.value);
  }

  @override
  void dispose() {
    MainShell.tab.removeListener(_onTabChanged);
    super.dispose();
  }

  Future<void> _loadUserData() async {
    final tx = context.read<TransactionProvider>();
    final budgets = context.read<BudgetProvider>();
    final goals = context.read<GoalsProvider>();
    final recurring = context.read<RecurringProvider>();
    final insights = context.read<InsightsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await Future.wait([tx.load(), budgets.load(), goals.load(), recurring.load(), insights.load()]);
      await _applyRecurring();
    } catch (e) {
      // Usually: Firestore rules not published, or no internet on the very first login
      debugPrint('Could not load data from Cloud Firestore: $e');
      messenger.showSnackBar(SnackBar(content: Text(tr('Could not load your data. Check your internet and try again.'))));
    }
  }

  Future<void> _applyRecurring() async {
    final recurring = context.read<RecurringProvider>();
    final tx = context.read<TransactionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final added = await recurring.applyDue();
    if (added > 0) {
      await tx.load();
      messenger.showSnackBar(SnackBar(
        content: Text(tr('Added {0} recurring transaction(s) for this month', [added])),
      ));
    }
  }

  Widget _navItem(int i, IconData icon, String label) {
    final selected = _index == i;
    final color = selected ? AppColors.accent : Colors.white70;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => MainShell.tab.value = i,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 2),
            Text(tr(label),
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                )),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(index: _index, children: _screens),
          // Floating AI assistant, always visible on the main tabs
          Builder(
            builder: (ctx) => PositionedDirectional(
              end: 16,
              bottom: MediaQuery.of(ctx).padding.bottom + 16,
              child: const AiAssistantBubble(),
            ),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        tooltip: tr('Add transaction'),
        shape: const CircleBorder(),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const AddEditTransactionScreen()),
        ),
        child: const Icon(Icons.add, size: 30),
      ),
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8,
        color: context.navBarColor,
        height: 68,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _navItem(0, Icons.home_rounded, 'Home'),
            _navItem(1, Icons.receipt_long_rounded, 'History'),
            const SizedBox(width: 48), // space for the + button
            _navItem(2, Icons.bar_chart_rounded, 'Analytics'),
            _navItem(3, Icons.savings_rounded, 'Budget'),
          ],
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\screens\main_shell.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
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
'@ | Set-Content -Encoding utf8 'lib\screens\pin_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../models/recurring.dart';
import '../providers/recurring_provider.dart';
import '../widgets/empty_state.dart';
import 'add_recurring_screen.dart';

class RecurringScreen extends StatelessWidget {
  const RecurringScreen({super.key});

  Future<void> _delete(BuildContext context, RecurringRule r) async {
    final provider = context.read<RecurringProvider>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Stop this recurring transaction?')),
        content: Text(tr('Transactions that were already added will stay in your history.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Stop'))),
        ],
      ),
    );
    if (ok == true) await provider.remove(r);
  }

  @override
  Widget build(BuildContext context) {
    final rules = context.watch<RecurringProvider>().rules;

    return Scaffold(
      appBar: AppBar(title: Text(tr('Recurring transactions'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => AddRecurringScreen())),
        icon: Icon(Icons.add),
        label: Text(tr('Add recurring')),
      ),
      body: rules.isEmpty
          ? EmptyState(
              icon: Icons.autorenew,
              message: tr('No recurring transactions yet.\nAdd rent, fees, salary or subscriptions once and they are added automatically every month.'),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 90),
              children: [
                Card(
                  color: context.softBg,
                  child: Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(tr('Each item is added to your transactions automatically on its day every month, when you open the app.')),
                  ),
                ),
                SizedBox(height: 8),
                for (final r in rules)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: categoryInfo(r.category).color.withValues(alpha: 0.15),
                        child: Icon(categoryInfo(r.category).icon, color: categoryInfo(r.category).color),
                      ),
                      title: Text((r.note ?? '').isEmpty ? trCat(r.category) : r.note!,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text(tr('{0} | every month on day {1}', [trCat(r.category), r.dayOfMonth])),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '${r.isIncome ? '+' : '-'} ${formatMoney(r.amount)}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: r.isIncome ? AppColors.income : AppColors.expense,
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.delete_outline),
                            tooltip: tr('Stop'),
                            onPressed: () => _delete(context, r),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\screens\recurring_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/app_theme.dart';
import '../core/demo_data.dart';
import '../providers/settings_provider.dart';
import '../core/validators.dart';
import '../providers/budget_provider.dart';
import '../providers/goals_provider.dart';
import '../providers/insights_provider.dart';
import '../providers/recurring_provider.dart';
import '../providers/transaction_provider.dart';
import '../services/ai_service.dart';
import 'goals_screen.dart';
import 'pin_screen.dart';
import '../services/biometric_service.dart';
import 'recurring_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _editName(BuildContext context) async {
    final settings = context.read<SettingsProvider>();
    final ctrl = TextEditingController(text: settings.name ?? '');
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Your name')),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: validateName,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(c, true);
            },
            child: Text(tr('Save')),
          ),
        ],
      ),
    );
    if (ok == true) {
      await settings.setName(cleanName(ctrl.text));
    }
  }

  Future<void> _testAi(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(tr('Testing the AI connection...'))));
    final result = await AiService().testConnection();
    messenger.hideCurrentSnackBar();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(result == null ? Icons.check_circle : Icons.error_outline,
            color: result == null ? AppColors.income : AppColors.expense, size: 40),
        title: Text(result == null ? tr('AI is working') : tr('AI is not working')),
        content: Text(result == null ? tr('The app connected to the Claude API successfully.') : tr(result)),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('OK')))],
      ),
    );
  }

  Future<void> _togglePin(BuildContext context, bool turnOn) async {
    final messenger = ScaffoldMessenger.of(context);
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PinScreen(mode: turnOn ? PinMode.create : PinMode.turnOff),
      ),
    );
    if (changed == true) {
      messenger.showSnackBar(SnackBar(
        content: Text(turnOn ? tr('App lock turned on') : tr('App lock turned off')),
      ));
    }
  }

  Future<void> _changePassword(BuildContext context) async {
    final settings = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final current = TextEditingController();
    final next = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Change password')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: current, obscureText: true, decoration: InputDecoration(labelText: tr('Current password'))),
            SizedBox(height: 12),
            TextField(controller: next, obscureText: true, decoration: InputDecoration(labelText: tr('New password'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Save'))),
        ],
      ),
    );
    if (ok != true) return;
    if (next.text.length < 6) {
      messenger.showSnackBar(SnackBar(content: Text(tr('Password must be at least 6 characters'))));
      return;
    }
    final error = await settings.changePassword(current.text, next.text);
    messenger.showSnackBar(SnackBar(
      content: Text(error == null ? tr('Password changed') : tr(error)),
    ));
  }

  Future<void> _toggleBiometric(BuildContext context, bool turnOn) async {
    final settings = context.read<SettingsProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (!turnOn) {
      await settings.setBiometric(false);
      return;
    }
    if (!await BiometricService.available()) {
      messenger.showSnackBar(SnackBar(
        content: Text(tr('Fingerprint is not available. Add a fingerprint in the phone settings first.')),
      ));
      return;
    }
    final ok = await BiometricService.authenticate(tr('Confirm your fingerprint'));
    if (ok) {
      await settings.setBiometric(true);
      messenger.showSnackBar(SnackBar(content: Text(tr('Fingerprint unlock turned on'))));
    }
  }

  Future<bool> _confirm(BuildContext context, String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr(title)),
        content: Text(tr(body)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr(action))),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _loadDemo(BuildContext context) async {
    final tx = context.read<TransactionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    await insertDemoData();
    await tx.load();
    messenger.showSnackBar(SnackBar(content: Text(tr('Demo data added'))));
  }

  Future<void> _clearAll(BuildContext context) async {
    final tx = context.read<TransactionProvider>();
    final messenger = ScaffoldMessenger.of(context);
    if (!await _confirm(context, 'Delete all transactions?', 'This cannot be undone.', 'Delete all')) return;
    await tx.clearAll();
    messenger.showSnackBar(SnackBar(content: Text(tr('All transactions deleted'))));
  }

  Future<void> _resetAlerts(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where((k) => k.startsWith('alert_')).toList();
    for (final k in keys) {
      await prefs.remove(k);
    }
    messenger.showSnackBar(SnackBar(content: Text(tr('Budget alerts will show again'))));
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(tr('Settings'))),
      body: ListView(
        children: [
          _Header('Profile'),
          ListTile(
            leading: Icon(Icons.person_outline),
            title: Text(tr('Name')),
            subtitle: Text(settings.name ?? ''),
            trailing: Icon(Icons.edit),
            onTap: () => _editName(context),
          ),
          ListTile(
            leading: Icon(Icons.email_outlined),
            title: Text(tr('Email')),
            subtitle: Text(settings.email ?? ''),
          ),
          ListTile(
            leading: Icon(Icons.password),
            title: Text(tr('Change password')),
            trailing: Icon(Icons.chevron_right),
            onTap: () => _changePassword(context),
          ),
          ListTile(
            leading: Icon(Icons.logout, color: AppColors.expense),
            title: Text(tr('Log out'), style: TextStyle(color: AppColors.expense)),
            onTap: () => confirmLogout(context),
          ),
          _Header('Appearance'),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(value: ThemeMode.system, label: Text(tr('System')), icon: Icon(Icons.brightness_auto)),
                ButtonSegment(value: ThemeMode.light, label: Text(tr('Light')), icon: Icon(Icons.light_mode)),
                ButtonSegment(value: ThemeMode.dark, label: Text(tr('Dark')), icon: Icon(Icons.dark_mode)),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (s) => settings.setThemeMode(s.first),
            ),
          ),
          _Header('Language'),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'en', label: Text('English')),
                ButtonSegment(value: 'ur', label: Text('اردو')),
              ],
              selected: {settings.language},
              onSelectionChanged: (s) => settings.setLanguage(s.first),
            ),
          ),
          _Header('Planning'),
          ListTile(
            leading: Icon(Icons.autorenew),
            title: Text(tr('Recurring transactions')),
            subtitle: Text(tr('Rent, fees, salary or subscriptions added every month')),
            trailing: Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RecurringScreen())),
          ),
          ListTile(
            leading: Icon(Icons.flag_outlined),
            title: Text(tr('Savings goals')),
            subtitle: Text(tr('Save towards things you want')),
            trailing: Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => GoalsScreen())),
          ),
          _Header('Security'),
          SwitchListTile(
            secondary: Icon(Icons.pin_outlined),
            title: Text(tr('App lock (PIN)')),
            subtitle: Text(tr('Ask for a 4-digit PIN when the app opens')),
            value: settings.pinEnabled,
            onChanged: (v) => _togglePin(context, v),
          ),
          if (settings.pinEnabled)
            SwitchListTile(
              secondary: Icon(Icons.fingerprint),
              title: Text(tr('Unlock with fingerprint')),
              subtitle: Text(tr('Use your fingerprint instead of typing the PIN')),
              value: settings.biometric,
              onChanged: (v) => _toggleBiometric(context, v),
            ),
          _Header('Data'),
          ListTile(
            leading: Icon(Icons.wifi_tethering),
            title: Text(tr('Test AI connection')),
            subtitle: Text(tr('Checks the API key and internet connection')),
            onTap: () => _testAi(context),
          ),
          ListTile(
            leading: Icon(Icons.dataset_outlined),
            title: Text(tr('Load demo data')),
            subtitle: Text(tr('Adds sample transactions for 2 months')),
            onTap: () => _loadDemo(context),
          ),
          ListTile(
            leading: Icon(Icons.notifications_active_outlined),
            title: Text(tr('Reset budget alerts')),
            subtitle: Text(tr('Show 80% and 100% alerts again this month')),
            onTap: () => _resetAlerts(context),
          ),
          ListTile(
            leading: Icon(Icons.delete_forever_outlined, color: AppColors.expense),
            title: Text(tr('Clear all transactions'), style: TextStyle(color: AppColors.expense)),
            onTap: () => _clearAll(context),
          ),
          _Header('Privacy'),
          ListTile(
            leading: Icon(Icons.lock_outline),
            title: Text(tr('Your data is private')),
            subtitle: Text(tr(
                'All transactions, budgets, goals and recurring items are stored in Cloud Firestore '
                'under your own account, protected by security rules so only you can read them. '
                'When you ask for AI insights, only monthly totals by category are sent to the AI. '
                'Your PIN is stored on this phone only as a secure hash.')),
          ),
          ListTile(
            leading: Icon(Icons.info_outline),
            title: Text(tr('Not financial advice')),
            subtitle: Text(tr('AI insights are general guidance for learning and budgeting.')),
          ),
          _Header('About'),
          ListTile(
            leading: Icon(Icons.trending_up),
            title: Text(tr('AI-Powered Personal Finance Assistant')),
            subtitle: Text(tr('Version 1.0.0\nBuilt with Flutter, Firebase (Auth + Cloud Firestore), Provider and the Claude API')),
            isThreeLine: true,
          ),
          SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final String text;
  const _Header(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(tr(text).toUpperCase(),
          style: TextStyle(
              fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary, letterSpacing: 1)),
    );
  }
}

/// Asks for confirmation, closes open pages and logs out.
Future<void> confirmLogout(BuildContext context) async {
  final settings = context.read<SettingsProvider>();
  final tx = context.read<TransactionProvider>();
  final budgets = context.read<BudgetProvider>();
  final goals = context.read<GoalsProvider>();
  final recurring = context.read<RecurringProvider>();
  final insights = context.read<InsightsProvider>();
  final nav = Navigator.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(tr('Log out?')),
      content: Text(tr('You will need your email and password to log in again.')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Log out'))),
      ],
    ),
  );
  if (ok != true) return;
  nav.popUntil((route) => route.isFirst);
  await settings.logout();
  // Remove this user's data from memory (the database keeps it for next login)
  tx.clear();
  budgets.clear();
  goals.clear();
  recurring.clear();
  insights.clear();
}
'@ | Set-Content -Encoding utf8 'lib\screens\settings_screen.dart'

New-Item -ItemType Directory -Force 'lib\screens' | Out-Null
@'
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
'@ | Set-Content -Encoding utf8 'lib\screens\welcome_screen.dart'

New-Item -ItemType Directory -Force 'lib\services' | Out-Null
@'
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import '../core/strings.dart';

class AiException implements Exception {
  final String message;
  AiException(this.message);
  @override
  String toString() => message;
}

class AiService {
  static const _url = 'https://api.anthropic.com/v1/messages';
  // The first model is used; the second is tried only if the first is not available
  static const _models = ['claude-haiku-5-5', 'claude-sonnet-5-5'];

  static const _insightsPrompt = """
You are a friendly personal finance coach for a university student in Pakistan.
Below is a JSON summary of their spending for the current month (amounts in PKR).
The month may not be finished yet: see day_of_month and days_in_month.

Reply in simple English using exactly these three headings, each on its own line:
Overview
What I noticed
What to do next

Under Overview write 2 sentences.
Under What I noticed write 3 short bullet points that mention real numbers from the data.
Under What to do next write 3 specific, realistic actions.
Start each bullet with "- ". Do not use markdown symbols such as ** or #.
Keep the whole reply under 200 words.
Do not give investment advice and do not invent any data that is not in the summary.
""";

  static const _chatPrompt = """
You are a friendly personal finance coach inside a budgeting app for a university student in Pakistan.
Answer the user's questions using only the JSON spending summary below (amounts in PKR).
The current month may not be finished: see day_of_month and days_in_month.
Reply in simple English in under 120 words. Use short paragraphs or "- " bullets.
Do not use markdown symbols such as ** or #.
Mention real numbers from the data when helpful. If the summary does not contain what is needed, say so honestly.
Do not give investment advice and do not invent data.
""";

  /// Reads the key from .env and removes spaces, quotes, hidden characters
  /// and Windows line endings that would break the request.
  static String _apiKey() {
    for (final e in dotenv.isInitialized ? dotenv.env.entries : const <MapEntry<String, String>>[]) {
      final name = e.key.replaceAll('\uFEFF', '').trim();
      if (name == 'ANTHROPIC_API_KEY') {
        return e.value.replaceAll('"', '').replaceAll("'", '').replaceAll('\r', '').trim();
      }
    }
    return '';
  }

  /// Reads Anthropic's own error message from a failed response.
  static String _apiMessage(String body) {
    try {
      final data = jsonDecode(body) as Map<String, dynamic>;
      return ((data['error'] as Map<String, dynamic>?)?['message'] as String?) ?? '';
    } catch (_) {
      return '';
    }
  }

  Future<String> _send({
    String? system,
    required List<Map<String, String>> messages,
    int maxTokens = 600,
  }) async {
    final key = _apiKey();
    if (key.isEmpty) throw AiException('API key is missing from the .env file.');

    for (var i = 0; i < _models.length; i++) {
      final body = <String, dynamic>{
        'model': _models[i],
        'max_tokens': maxTokens,
        'messages': messages,
      };
      if (system != null) body['system'] = system;

      final http.Response res;
      try {
        res = await http
            .post(
              Uri.parse(_url),
              headers: {
                'x-api-key': key,
                'anthropic-version': '2023-06-01',
                'content-type': 'application/json',
              },
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 40));
      } on TimeoutException {
        throw AiException('The request took too long. Check your internet and try again.');
      } on SocketException {
        throw AiException('No internet connection. Connect to Wi-Fi or mobile data and try again.');
      } on HandshakeException {
        throw AiException("Secure connection failed. Check that the phone's date and time are correct.");
      } on http.ClientException catch (e) {
        debugPrint('AI network error: $e');
        throw AiException('No internet connection. Connect to Wi-Fi or mobile data and try again.');
      }

      final text = utf8.decode(res.bodyBytes);
      if (res.statusCode == 200) {
        final data = jsonDecode(text) as Map<String, dynamic>;
        final content = (data['content'] as List?) ?? const [];
        final reply = content
            .where((c) => c is Map && c['type'] == 'text')
            .map((c) => c['text'] as String)
            .join('\n')
            .replaceAll('**', '')
            .trim();
        if (reply.isEmpty) throw AiException('The AI returned an empty answer. Please try again.');
        return reply;
      }

      final apiMessage = _apiMessage(text);
      debugPrint('AI error ${res.statusCode}: $apiMessage');
      // Model not available for this key: try the next model
      if (res.statusCode == 404 && i < _models.length - 1) continue;
      if (res.statusCode == 401) throw AiException('The API key is not valid. Check the key in the .env file.');
      if (res.statusCode == 403) throw AiException('This API key is not allowed to use the AI. Check your Claude Console account.');
      if (res.statusCode == 400 && apiMessage.toLowerCase().contains('credit')) {
        throw AiException('Your API credit is too low. Add credit in the Claude Console (Billing).');
      }
      if (res.statusCode == 429) throw AiException('Too many requests. Please wait a minute and try again.');
      if (res.statusCode >= 500) throw AiException('The AI service is busy. Please try again shortly.');
      throw AiException(apiMessage.isEmpty
          ? 'AI request failed (code ${res.statusCode}).'
          : 'AI request failed: $apiMessage');
    }
    throw AiException('No AI model is available for this API key.');
  }

  /// Sends a tiny request. Returns null when the AI works, otherwise the reason.
  Future<String?> testConnection() async {
    try {
      await _send(messages: [
        {'role': 'user', 'content': 'Reply with the word OK.'}
      ], maxTokens: 10);
      return null;
    } on AiException catch (e) {
      return e.message;
    } catch (e) {
      debugPrint('AI test error: $e');
      return 'Could not reach the AI. Check your internet connection and try again.';
    }
  }

  static const _urduInsights =
      '\nWrite the three headings exactly in English as shown above, '
      'but write everything else in simple Urdu using Urdu script.';

  Future<String> getInsights(Map<String, dynamic> summary) => _send(
        messages: [
          {'role': 'user', 'content': '$_insightsPrompt${S.urdu ? _urduInsights : ''}\n\n${jsonEncode(summary)}'}
        ],
      );

  /// history = previous messages, starting with a user message and alternating.
  Future<String> ask(Map<String, dynamic> summary, List<Map<String, String>> history) => _send(
        system: '$_chatPrompt${S.urdu ? '\nReply in simple Urdu using Urdu script.' : ''}\n\nSpending summary:\n${jsonEncode(summary)}',
        messages: history,
        maxTokens: 400,
      );
}
'@ | Set-Content -Encoding utf8 'lib\services\ai_service.dart'

New-Item -ItemType Directory -Force 'lib\services' | Out-Null
@'
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Fingerprint / face unlock using the phone's own security.
class BiometricService {
  static final _auth = LocalAuthentication();

  /// True when the phone has a fingerprint sensor and a fingerprint is enrolled.
  static Future<bool> available() async {
    try {
      final canCheck = await _auth.canCheckBiometrics;
      final supported = await _auth.isDeviceSupported();
      if (!canCheck || !supported) return false;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Shows the system fingerprint dialog. Returns true on success.
  static Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
'@ | Set-Content -Encoding utf8 'lib\services\biometric_service.dart'

New-Item -ItemType Directory -Force 'lib\services' | Out-Null
@'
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
'@ | Set-Content -Encoding utf8 'lib\services\export_service.dart'

New-Item -ItemType Directory -Force 'lib\services' | Out-Null
@'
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
'@ | Set-Content -Encoding utf8 'lib\services\report_service.dart'

New-Item -ItemType Directory -Force 'lib\widgets' | Out-Null
@'
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/strings.dart';
import '../providers/settings_provider.dart';
import '../screens/ai_insights_screen.dart';
import '../screens/ask_ai_screen.dart';

/// Floating AI assistant button shown above the bottom bar on the main tabs.
class AiAssistantBubble extends StatefulWidget {
  const AiAssistantBubble({super.key});

  @override
  State<AiAssistantBubble> createState() => _AiAssistantBubbleState();
}

class _AiAssistantBubbleState extends State<AiAssistantBubble>
    with SingleTickerProviderStateMixin {
  static bool _labelClosed = false; // hide the "Need help?" label for this session
  late final AnimationController _pulse;

  static const _suggestions = [
    'Where am I spending the most?',
    'How can I save Rs. 5,000 this month?',
    'Am I on track with my budgets?',
    'Compare this month with last month',
  ];

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
      ..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  void _open(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  void _showPanel() {
    setState(() => _labelClosed = true);
    final name = context.read<SettingsProvider>().name ?? '';
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(colors: [AppColors.primary, AppColors.blue]),
                    ),
                    child: const Icon(Icons.auto_awesome, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Hi {0}! Need help with your money?', [name]),
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 2),
                        Text(tr('Your AI assistant can explain your spending and give you tips.'),
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(sheet);
                  _open(const AskAiScreen());
                },
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                icon: const Icon(Icons.chat_outlined),
                label: Text(tr('Ask AI a question')),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(sheet);
                  _open(const AiInsightsScreen());
                },
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                icon: const Icon(Icons.insights),
                label: Text(tr('Get spending insights')),
              ),
              const SizedBox(height: 16),
              Text(tr('Try asking'),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final s in _suggestions)
                    ActionChip(
                      avatar: const Icon(Icons.chat_bubble_outline, size: 16, color: AppColors.primary),
                      label: Text(tr(s)),
                      onPressed: () {
                        Navigator.pop(sheet);
                        _open(AskAiScreen(initialQuestion: tr(s)));
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!_labelClosed)
          Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(20),
            color: Theme.of(context).colorScheme.surface,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: _showPanel,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(14, 8, 4, 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tr('Need help? Ask AI'),
                        style: TextStyle(fontWeight: FontWeight.w600, color: context.strongText)),
                    const SizedBox(width: 2),
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => setState(() => _labelClosed = true),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(Icons.close, size: 16),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (!_labelClosed) const SizedBox(width: 8),
        ScaleTransition(
          scale: Tween(begin: 1.0, end: 1.08).animate(
            CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
          ),
          child: Material(
            shape: const CircleBorder(),
            elevation: 6,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _showPanel,
              child: Ink(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [AppColors.primary, AppColors.blue],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Tooltip(
                  message: tr('AI assistant'),
                  child: const Icon(Icons.auto_awesome, color: Colors.white, size: 26),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\widgets\ai_assistant_bubble.dart'

New-Item -ItemType Directory -Force 'lib\widgets' | Out-Null
@'
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/strings.dart';
import '../providers/settings_provider.dart';
import '../providers/transaction_provider.dart';
import '../screens/goals_screen.dart';
import '../screens/main_shell.dart';
import '../screens/recurring_screen.dart';
import '../screens/settings_screen.dart';

/// Side menu (opens with the menu button or by swiping from the edge).
class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final tx = context.watch<TransactionProvider>();
    final currentTab = MainShell.tab.value;

    void goToTab(int i) {
      Navigator.pop(context); // close the drawer
      MainShell.tab.value = i;
    }

    void open(Widget page) {
      Navigator.pop(context);
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    }

    Widget tabItem(int i, IconData icon, String label) => ListTile(
          leading: Icon(icon),
          title: Text(tr(label)),
          selected: currentTab == i,
          selectedTileColor: context.softBg,
          onTap: () => goToTab(i),
        );

    Widget pageItem(IconData icon, String label, Widget page) => ListTile(
          leading: Icon(icon),
          title: Text(tr(label)),
          onTap: () => open(page),
        );

    return Drawer(
      child: Column(
        children: [
          // Header
          Container(
            width: double.infinity,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 24, 20, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.dark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 28,
                  backgroundColor: Colors.white,
                  child: Icon(Icons.trending_up, color: AppColors.primary, size: 30),
                ),
                const SizedBox(height: 12),
                Text(settings.name ?? '',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(tr('Balance: {0}', [formatMoney(tx.balance)]),
                    style: const TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          // Menu items
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                tabItem(0, Icons.home_outlined, 'Home'),
                tabItem(1, Icons.receipt_long_outlined, 'History'),
                tabItem(2, Icons.pie_chart_outline, 'Analytics'),
                tabItem(3, Icons.savings_outlined, 'Budget'),
                const Divider(),
                pageItem(Icons.flag_outlined, 'Savings goals', const GoalsScreen()),
                pageItem(Icons.autorenew, 'Recurring transactions', const RecurringScreen()),
                const Divider(),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: Text(tr('Dark mode')),
                  value: settings.themeMode == ThemeMode.dark ||
                      (settings.themeMode == ThemeMode.system && context.isDark),
                  onChanged: (v) => settings.setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
                ),
                ListTile(
                  leading: const Icon(Icons.translate),
                  title: Text(settings.isUrdu ? 'English' : 'اردو'),
                  onTap: () {
                    Navigator.pop(context);
                    settings.setLanguage(settings.isUrdu ? 'en' : 'ur');
                  },
                ),
                pageItem(Icons.settings_outlined, 'Settings', const SettingsScreen()),
                ListTile(
                  leading: const Icon(Icons.logout, color: AppColors.expense),
                  title: Text(tr('Log out'), style: const TextStyle(color: AppColors.expense)),
                  onTap: () {
                    Navigator.pop(context);
                    confirmLogout(context);
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(tr('Finance Assistant') + '  v1.0.0',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
          ),
        ],
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\widgets\app_drawer.dart'

New-Item -ItemType Directory -Force 'lib\widgets' | Out-Null
@'
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../core/strings.dart';
import '../providers/budget_provider.dart';
import '../providers/transaction_provider.dart';

/// Lists every category that is over budget (red) or above 80% (orange),
/// with the limit, amount spent and amount over. Rebuilds automatically
/// whenever a transaction or budget changes.
class BudgetAlertsCard extends StatelessWidget {
  const BudgetAlertsCard({super.key});

  @override
  Widget build(BuildContext context) {
    final tx = context.watch<TransactionProvider>();
    final budgets = context.watch<BudgetProvider>();
    final statuses = budgets.statuses(tx.categoryTotals(DateTime.now()));
    final exceeded = statuses.where((s) => s.exceeded).toList();
    final near = statuses.where((s) => s.nearLimit).toList();
    if (exceeded.isEmpty && near.isEmpty) return const SizedBox.shrink();

    Widget row(BudgetStatus s) {
      final color = s.exceeded ? AppColors.expense : AppColors.warning;
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(s.exceeded ? Icons.error : Icons.warning_amber_rounded, color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.exceeded
                        ? tr('You have exceeded your {0} budget.', [trCat(s.category)])
                        : tr('Your {0} budget is at {1}%.', [trCat(s.category), (s.usage * 100).round()]),
                    style: TextStyle(fontWeight: FontWeight.bold, color: color),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    s.exceeded
                        ? tr('Limit {0} | Spent {1} | Over by {2}',
                            [formatMoney(s.limit), formatMoney(s.spent), formatMoney(s.overBy)])
                        : tr('Limit {0} | Spent {1} | {2} left',
                            [formatMoney(s.limit), formatMoney(s.spent), formatMoney(s.left)]),
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      color: exceeded.isNotEmpty
          ? AppColors.expense.withValues(alpha: context.isDark ? 0.18 : 0.07)
          : AppColors.warning.withValues(alpha: context.isDark ? 0.18 : 0.07),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.notifications_active_outlined,
                    color: exceeded.isNotEmpty ? AppColors.expense : AppColors.warning),
                const SizedBox(width: 8),
                Text(
                  exceeded.isNotEmpty
                      ? tr('{0} categories over budget', [exceeded.length])
                      : tr('Budget alerts'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
            for (final s in exceeded) row(s),
            for (final s in near) row(s),
          ],
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\widgets\budget_alerts_card.dart'

New-Item -ItemType Directory -Force 'lib\widgets' | Out-Null
@'
import 'package:flutter/material.dart';
import '../core/strings.dart';
import '../core/app_theme.dart';

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? buttonText;
  final VoidCallback? onPressed;

  EmptyState({
    super.key,
    required this.icon,
    required this.message,
    this.buttonText,
    this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: AppColors.primary.withValues(alpha: 0.4)),
            SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge),
            if (buttonText != null) ...[
              SizedBox(height: 16),
              FilledButton(onPressed: onPressed, child: Text(buttonText!)),
            ],
          ],
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\widgets\empty_state.dart'

New-Item -ItemType Directory -Force 'lib\widgets' | Out-Null
@'
import 'package:flutter/material.dart';
import '../core/strings.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../core/formatters.dart';
import '../providers/goals_provider.dart';
import '../screens/goals_screen.dart';

/// Small card on Home that shows savings goals progress.
class GoalsSummaryCard extends StatelessWidget {
  const GoalsSummaryCard({super.key});

  @override
  Widget build(BuildContext context) {
    final goals = context.watch<GoalsProvider>().goals;
    void open() => Navigator.push(
        context, MaterialPageRoute(builder: (_) => GoalsScreen()));

    if (goals.isEmpty) {
      return Card(
        child: ListTile(
          onTap: open,
          leading: CircleAvatar(
            backgroundColor: context.softBg,
            child: Icon(Icons.flag_outlined, color: AppColors.primary),
          ),
          title: Text(tr('Savings goals'), style: TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text(tr('Save for something, like a new laptop')),
          trailing: Icon(Icons.chevron_right),
        ),
      );
    }

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: open,
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(tr('Savings goals'), style: TextStyle(fontWeight: FontWeight.bold)),
                  Spacer(),
                  Icon(Icons.chevron_right),
                ],
              ),
              SizedBox(height: 8),
              for (final g in goals.take(2))
                Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(g.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                          Text('${formatMoney(g.saved)} / ${formatMoney(g.target)}',
                              style: TextStyle(fontSize: 12)),
                        ],
                      ),
                      SizedBox(height: 4),
                      LinearProgressIndicator(
                        value: g.progress,
                        minHeight: 6,
                        color: g.reached ? AppColors.income : AppColors.primary,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\widgets\goals_summary_card.dart'

New-Item -ItemType Directory -Force 'lib\widgets' | Out-Null
@'
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/app_theme.dart';
import '../core/strings.dart';

/// Month grid. Days with spending get an orange dot; tap a day to select it.
class MonthCalendar extends StatelessWidget {
  final DateTime month;
  final Map<int, int> daily; // day -> amount spent
  final int? selectedDay;
  final ValueChanged<int> onSelect;

  const MonthCalendar({
    super.key,
    required this.month,
    required this.daily,
    required this.selectedDay,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    final lead = DateTime(month.year, month.month, 1).weekday % 7; // Sunday first
    final now = DateTime.now();
    final locale = S.urdu ? 'ur' : 'en_US';
    // 1 January 2023 was a Sunday
    final weekdays = [
      for (var i = 0; i < 7; i++) DateFormat('EEEEE', locale).format(DateTime(2023, 1, 1 + i)),
    ];

    Widget dayCell(int d) {
      final date = DateTime(month.year, month.month, d);
      final selected = d == selectedDay;
      final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
      final future = date.isAfter(now);
      final spent = (daily[d] ?? 0) > 0;
      return InkWell(
        customBorder: const CircleBorder(),
        onTap: future ? null : () => onSelect(d),
        child: Container(
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected ? AppColors.primary : null,
            border: isToday && !selected ? Border.all(color: AppColors.primary, width: 1.5) : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$d',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  color: selected ? Colors.white : (future ? Colors.grey : null),
                ),
              ),
              if (spent)
                Container(
                  width: 5,
                  height: 5,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected ? Colors.white : AppColors.accent,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            for (final w in weekdays)
              Expanded(
                child: Center(
                  child: Text(w,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            for (var i = 0; i < lead; i++) const SizedBox(),
            for (var d = 1; d <= days; d++) dayCell(d),
          ],
        ),
      ],
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\widgets\month_calendar.dart'

New-Item -ItemType Directory -Force 'lib\widgets' | Out-Null
@'
import 'package:flutter/material.dart';
import '../core/strings.dart';
import '../core/app_theme.dart';
import '../core/constants.dart';
import '../core/formatters.dart';
import '../models/transaction.dart';

class TransactionTile extends StatelessWidget {
  final TransactionModel t;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const TransactionTile({super.key, required this.t, this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final info = categoryInfo(t.category);
    final hasNote = (t.note ?? '').isNotEmpty;
    return ListTile(
      onTap: onTap,
      onLongPress: onLongPress,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: info.color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(info.icon, color: Colors.white, size: 22),
      ),
      title: Text(hasNote ? t.note! : trCat(t.category),
          maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text('${trCat(t.category)} | ${formatDate(t.date)}'),
      trailing: Text(
        '${t.isIncome ? '+' : '-'} ${formatMoney(t.amount)}',
        style: TextStyle(
          color: t.isIncome ? AppColors.income : AppColors.expense,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
'@ | Set-Content -Encoding utf8 'lib\widgets\transaction_tile.dart'

New-Item -ItemType Directory -Force 'test' | Out-Null
@'
import 'package:flutter_test/flutter_test.dart';
import 'package:finance_assistant/core/constants.dart';
import 'package:finance_assistant/core/formatters.dart';
import 'package:finance_assistant/core/validators.dart';
import 'package:finance_assistant/providers/budget_provider.dart';
import 'package:finance_assistant/models/budget.dart';
import 'package:finance_assistant/models/transaction.dart';

void main() {
  group('Formatters', () {
    test('formats money with commas', () {
      expect(formatMoney(12500), 'Rs. 12,500');
      expect(formatMoney(0), 'Rs. 0');
      expect(formatMoney(1000000), 'Rs. 1,000,000');
    });

    test('formats dates for the database', () {
      expect(dbDate(DateTime(2026, 11, 5)), '2026-11-05');
    });
  });

  group('TransactionModel', () {
    test('toMap and fromMap give the same transaction back', () {
      final t = TransactionModel(
        id: 1,
        type: 'expense',
        amount: 1500,
        category: 'Food',
        date: DateTime(2026, 11, 5),
        note: 'Lunch',
      );
      final back = TransactionModel.fromMap(t.toMap());
      expect(back.id, 1);
      expect(back.amount, 1500);
      expect(back.category, 'Food');
      expect(back.date, DateTime(2026, 11, 5));
      expect(back.note, 'Lunch');
      expect(back.isIncome, false);
    });

    test('income is detected', () {
      final t = TransactionModel(
          type: 'income', amount: 100, category: 'Salary', date: DateTime(2026));
      expect(t.isIncome, true);
    });
  });

  group('Budget', () {
    test('toMap and fromMap', () {
      const b = Budget(category: 'Food', monthlyLimit: 10000);
      final back = Budget.fromMap(b.toMap());
      expect(back.category, 'Food');
      expect(back.monthlyLimit, 10000);
    });

    test('usage percentage', () {
      const limit = 10000;
      expect(8000 / limit >= 0.8, true); // warning level
      expect(10000 / limit >= 1.0, true); // over budget
      expect(5000 / limit >= 0.8, false); // safe
    });
  });

  group('Categories', () {
    test('known category returns its info', () {
      expect(categoryInfo('Food').name, 'Food');
    });

    test('unknown category falls back to Other', () {
      expect(categoryInfo('Something new').name, 'Other');
    });
  });

  group('Name validation', () {
    test('accepts letters and spaces', () {
      expect(validateName('Meerab Rizwan'), isNull);
      expect(validateName('\u0645\u06CC\u0631\u0628'), isNull); // Urdu letters
    });

    test('rejects numbers', () {
      expect(validateName('Meerab123'), 'Name cannot contain numbers');
      expect(validateName('12345'), 'Name cannot contain numbers');
    });

    test('rejects symbols', () {
      expect(validateName('Meerab@!'), 'Name can only contain letters and spaces');
    });

    test('rejects empty names', () {
      expect(validateName('   '), 'Please enter your name');
    });

    test('cleans extra spaces', () {
      expect(cleanName('  Meerab   Rizwan '), 'Meerab Rizwan');
    });
  });

  group('Email and password validation', () {
    test('email', () {
      expect(validateEmail('meerab@test.com'), isNull);
      expect(validateEmail('meerab.test.com'), 'Please enter a valid email');
    });

    test('password length', () {
      expect(validatePassword('12345'), 'Password must be at least 6 characters');
      expect(validatePassword('123456'), isNull);
    });
  });

  group('Budget status', () {
    test('exceeded category shows how much over', () {
      const s = BudgetStatus('Food', 3000, 3500);
      expect(s.exceeded, true);
      expect(s.overBy, 500);
    });

    test('near the limit at 80% or more', () {
      const s = BudgetStatus('Shopping', 10000, 8500);
      expect(s.exceeded, false);
      expect(s.nearLimit, true);
      expect(s.left, 1500);
    });

    test('safe below 80%', () {
      const s = BudgetStatus('Bills', 10000, 5000);
      expect(s.exceeded, false);
      expect(s.nearLimit, false);
    });
  });
}
'@ | Set-Content -Encoding utf8 'test\finance_test.dart'

# ---------- Logo and splash ----------
New-Item -ItemType Directory -Force 'assets\icon' | Out-Null
[IO.File]::WriteAllBytes((Join-Path (Get-Location) 'assets\icon\icon.png'), [Convert]::FromBase64String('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'))
[IO.File]::WriteAllBytes((Join-Path (Get-Location) 'assets\icon\icon_foreground.png'), [Convert]::FromBase64String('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AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAEB5/w/48jYuiHbFgQAAAABJRU5ErkJggg=='))
[IO.File]::WriteAllBytes((Join-Path (Get-Location) 'assets\icon\splash.png'), [Convert]::FromBase64String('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AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAABQzv8DkkWmKAVWAa4AAAAASUVORK5CYII='))
@'
flutter_launcher_icons:
  android: true
  ios: false
  image_path: "assets/icon/icon.png"
  adaptive_icon_background: "#64748B"
  adaptive_icon_foreground: "assets/icon/icon_foreground.png"
  min_sdk_android: 21
'@ | Set-Content -Encoding ascii 'flutter_launcher_icons.yaml'
@'
flutter_native_splash:
  color: "#64748B"
  image: assets/icon/splash.png
  android_12:
    color: "#64748B"
    image: assets/icon/splash.png
'@ | Set-Content -Encoding ascii 'flutter_native_splash.yaml'
dart run flutter_launcher_icons
dart run flutter_native_splash:create

Write-Host 'Finance Assistant now uses Firebase Auth + Cloud Firestore. Next: paste firestore.rules in Firebase, then flutter run (50 files)' -ForegroundColor Green
