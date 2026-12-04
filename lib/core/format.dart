import 'models.dart';

/// Current UI language and number style. Updated by the app shell whenever
/// settings change. Kept global so plain functions can translate text.
class Fmt {
  static String lang = 'ar';
  static bool latinDigits = true;
  static String currency = 'SAR';
  static bool get ar => lang == 'ar';
}

/// Inline translation: t('عربي', 'English').
String t(String ar, String en) => Fmt.ar ? ar : en;

const _arDigits = '٠١٢٣٤٥٦٧٨٩';

/// Converts Western digits to Arabic-Indic when the user asks for it.
String digits(String s) {
  if (Fmt.latinDigits) return s;
  final b = StringBuffer();
  for (final c in s.codeUnits) {
    if (c >= 48 && c <= 57) {
      b.write(_arDigits[c - 48]);
    } else if (c == 44) {
      b.write('٬');
    } else if (c == 46) {
      b.write('٫');
    } else {
      b.writeCharCode(c);
    }
  }
  return b.toString();
}

/// Reads Arabic-Indic and Western digits from user input.
String normalizeDigits(String s) {
  final b = StringBuffer();
  for (final c in s.runes) {
    if (c >= 0x0660 && c <= 0x0669) {
      b.write(c - 0x0660);
    } else if (c >= 0x06F0 && c <= 0x06F9) {
      b.write(c - 0x06F0);
    } else if (c == 0x066B) {
      b.write('.');
    } else if (c == 0x066C || c == 0x060C) {
      b.write(',');
    } else {
      b.writeCharCode(c);
    }
  }
  return b.toString();
}

String _group(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// Money in minor units -> "1,234.50". Drops ".00".
String money(int cents, {bool symbol = false, bool signed = false}) {
  final neg = cents < 0;
  final a = cents.abs();
  final whole = a ~/ 100;
  final frac = a % 100;
  var s = _group(whole);
  if (frac != 0) s += '.${frac.toString().padLeft(2, '0')}';
  if (neg) s = '-$s';
  if (signed && !neg && cents > 0) s = '+$s';
  if (symbol) s = '$s ${currencySymbol(Fmt.currency)}';
  return digits(s);
}

String currencySymbol(String code) {
  const ar = {
    'SAR': 'ر.س',
    'IQD': 'د.ع',
    'USD': '\$',
    'AED': 'د.إ',
    'EGP': 'ج.م',
    'KWD': 'د.ك',
    'JOD': 'د.أ',
    'QAR': 'ر.ق',
    'OMR': 'ر.ع',
    'BHD': 'د.ب',
  };
  return Fmt.ar ? (ar[code] ?? code) : code;
}

const supportedCurrencies = [
  'SAR', 'IQD', 'USD', 'AED', 'EGP', 'KWD', 'JOD', 'QAR', 'OMR', 'BHD'
];

/// Parses user text ("1,250.5", "١٢٥٠") into cents. Returns null if invalid.
int? parseMoney(String s) {
  final c = normalizeDigits(s).replaceAll(',', '').replaceAll(' ', '').trim();
  if (c.isEmpty) return null;
  final v = double.tryParse(c);
  if (v == null) return null;
  return (v * 100).round();
}

double? parseNum(String s) {
  final c = normalizeDigits(s).replaceAll(',', '').trim();
  return double.tryParse(c);
}

String qty(double q) {
  final s = q == q.roundToDouble() ? q.toStringAsFixed(0) : q.toStringAsFixed(2);
  return digits(s);
}

String num0(num n) => digits(_group(n.round()));

String pct(double v) => digits('${v.toStringAsFixed(v.abs() < 10 ? 1 : 0)}%');

String two(int n) => n.toString().padLeft(2, '0');
String fmtDate(DateTime d) => digits('${d.year}-${two(d.month)}-${two(d.day)}');
String fmtTime(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final pm = d.hour >= 12;
  return digits('$h:${two(d.minute)}') + (Fmt.ar ? (pm ? ' م' : ' ص') : (pm ? ' PM' : ' AM'));
}

String fmtDateTime(DateTime d) => '${fmtDate(d)}  ${fmtTime(d)}';

const _monthsAr = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
];
const _monthsEn = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
];
String monthName(int m) => Fmt.ar ? _monthsAr[m - 1] : _monthsEn[m - 1];

const _daysAr = ['الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
const _daysEn = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
String weekdayName(int weekday) =>
    Fmt.ar ? _daysAr[weekday - 1] : _daysEn[weekday - 1];

String fmtLongDate(DateTime d) =>
    '${weekdayName(d.weekday)}، ${digits('${d.day}')} ${monthName(d.month)} ${digits('${d.year}')}';

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

String accountName(String code) {
  final a = accountByCode(code);
  return Fmt.ar ? a.nameAr : a.nameEn;
}

String methodLabel(String m) {
  switch (m) {
    case 'cash':
      return t('نقدي', 'Cash');
    case 'card':
      return t('بطاقة', 'Card');
    case 'credit':
      return t('آجل', 'Credit');
    case 'bank':
      return t('بنك', 'Bank');
  }
  return m;
}
