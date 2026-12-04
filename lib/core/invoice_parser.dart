import 'format.dart';
import 'models.dart';

class ParsedLine {
  ParsedLine({
    required this.rawName,
    required this.qty,
    required this.unitPrice,
    required this.total,
    this.productId,
    this.confidence = 1,
    this.note,
  });
  String rawName;
  double qty;
  int unitPrice; // cents
  int total; // cents
  String? productId;
  double confidence; // 0..1
  String? note;
}

class ParsedInvoice {
  String? supplierName;
  String? number;
  DateTime? date;
  int? subtotal;
  int? tax;
  int? total;
  final List<ParsedLine> lines = [];
  final List<String> warnings = [];
  int get linesTotal => lines.fold(0, (a, l) => a + l.total);
}

/// Rule-based invoice reader. Works on text from any OCR engine, a PDF text
/// layer, or pasted text. No network, no paid API.
class InvoiceParser {
  InvoiceParser(this.products, this.parties);
  final List<Product> products;
  final List<Party> parties;

  static final _num = RegExp(r'\d+(?:[.,]\d+)*');
  static const _totalWords = [
    'الإجمالي', 'الاجمالي', 'المجموع الكلي', 'المبلغ الإجمالي', 'اجمالي', 'إجمالي',
    'grand total', 'total due', 'amount due', 'total'
  ];
  static const _subtotalWords = ['المجموع الفرعي', 'المجموع', 'قبل الضريبة', 'subtotal', 'sub total', 'sub-total'];
  static const _taxWords = ['ضريبة', 'القيمة المضافة', 'vat', 'tax'];
  static const _skipWords = [
    'فاتورة', 'invoice', 'رقم', 'تاريخ', 'date', 'الرقم الضريبي', 'tax id', 'vat no',
    'هاتف', 'phone', 'tel', 'عنوان', 'address', 'الصنف', 'البيان', 'الكمية', 'السعر',
    'description', 'qty', 'price', 'item', 'unit', 'مدفوع', 'المتبقي', 'balance', 'شكرا', 'thank',
    'خصم', 'discount',
  ];

  static String clean(String s) => normalizeDigits(s)
      .replaceAll(RegExp('[\u200e\u200f\u202a-\u202e\u061c]'), '')
      .replaceAll('\t', ' ');

  /// Arabic-aware key for fuzzy matching.
  static String key(String s) {
    var x = clean(s).toLowerCase();
    x = x.replaceAll(RegExp('[\u064b-\u065f\u0670\u0640]'), '');
    x = x
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ى', 'ي')
        .replaceAll('ة', 'ه')
        .replaceAll('ؤ', 'و')
        .replaceAll('ئ', 'ي');
    x = x.replaceAll(RegExp(r'[^\u0600-\u06ffa-z0-9 ]'), ' ');
    return x.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static double? _toDouble(String s) {
    var c = s.trim();
    if (c.isEmpty) return null;
    final hasComma = c.contains(',');
    final hasDot = c.contains('.');
    if (hasComma && hasDot) {
      // The last separator is the decimal one.
      if (c.lastIndexOf(',') > c.lastIndexOf('.')) {
        c = c.replaceAll('.', '').replaceAll(',', '.');
      } else {
        c = c.replaceAll(',', '');
      }
    } else if (hasComma) {
      final parts = c.split(',');
      // 1,250 is thousands; 12,50 is decimal.
      if (parts.length == 2 && parts[1].length != 3) {
        c = '${parts[0]}.${parts[1]}';
      } else {
        c = c.replaceAll(',', '');
      }
    }
    return double.tryParse(c);
  }

  static int _cents(double v) => (v * 100).round();

  ParsedInvoice parse(String raw) {
    final out = ParsedInvoice();
    final lines = clean(raw).split(RegExp(r'[\r\n]+')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    if (lines.isEmpty) {
      out.warnings.add('empty');
      return out;
    }

    // Date
    final dm = RegExp(r'(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})|(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})').firstMatch(lines.join('\n'));
    if (dm != null) {
      try {
        out.date = dm.group(1) != null
            ? DateTime(int.parse(dm.group(1)!), int.parse(dm.group(2)!), int.parse(dm.group(3)!))
            : DateTime(int.parse(dm.group(6)!), int.parse(dm.group(5)!), int.parse(dm.group(4)!));
      } catch (_) {}
    }

    // Invoice number
    for (final l in lines) {
      final m = RegExp(r'(?:رقم الفاتورة|فاتورة رقم|invoice\s*(?:no\.?|number|#)|inv\s*(?:no\.?|#)|no\.?)\s*[:#]?\s*([A-Za-z0-9\-\/]+)', caseSensitive: false).firstMatch(l);
      if (m != null && RegExp(r'\d').hasMatch(m.group(1)!)) {
        out.number = m.group(1);
        break;
      }
    }

    // Supplier: label first, else best fuzzy match in the text, else first plain line.
    for (final l in lines) {
      final m = RegExp(r'(?:المورد|اسم المورد|supplier|vendor|from|البائع)\s*[:\-]\s*(.+)', caseSensitive: false).firstMatch(l);
      if (m != null) {
        out.supplierName = m.group(1)!.trim();
        break;
      }
    }
    final suppliers = parties.where((p) => p.type == 'supplier').toList();
    if (out.supplierName == null) {
      final text = key(lines.take(8).join(' '));
      for (final p in suppliers) {
        if (text.contains(key(p.name))) {
          out.supplierName = p.name;
          break;
        }
      }
    }
    out.supplierName ??= lines.firstWhere(
      (l) => !_num.hasMatch(l) && l.length > 2 && !_has(l, _skipWords),
      orElse: () => '',
    ).trim().isEmpty ? null : lines.firstWhere((l) => !_num.hasMatch(l) && l.length > 2 && !_has(l, _skipWords));

    // Totals
    for (final l in lines) {
      final low = l.toLowerCase();
      final nums = _num.allMatches(l).map((m) => _toDouble(m.group(0)!)).whereType<double>().toList();
      if (nums.isEmpty) continue;
      final last = _cents(nums.last);
      if (_has(low, _taxWords) && !_has(low, ['الرقم الضريبي', 'tax id', 'vat no', 'vat number'])) {
        out.tax ??= last;
      } else if (_has(low, _subtotalWords) && !_has(low, _totalWords.where((w) => w != 'المجموع').toList()) && !low.contains('total due')) {
        out.subtotal ??= last;
      } else if (_has(low, _totalWords)) {
        out.total = last; // the last total line wins (grand total)
      }
    }

    // Item lines
    final productKeys = {for (final p in products) p.id: key(p.name)};
    for (final l in lines) {
      final low = l.toLowerCase();
      if (_has(low, _totalWords) || _has(low, _subtotalWords) || _has(low, _taxWords)) continue;
      if (_has(low, _skipWords) && _num.allMatches(l).length < 3) continue;
      final item = _parseItem(l);
      if (item == null) continue;
      // Match a product: barcode first, then fuzzy name.
      String? pid;
      var conf = item.confidence;
      final bc = RegExp(r'\b\d{8,14}\b').firstMatch(l)?.group(0);
      if (bc != null) {
        for (final p in products) {
          if (p.barcode == bc) pid = p.id;
        }
      }
      if (pid == null) {
        final m = _bestMatch(item.rawName, productKeys);
        if (m != null) {
          pid = m.$1;
          conf *= m.$2;
        } else {
          conf *= 0.6;
        }
      }
      item.productId = pid;
      item.confidence = conf;
      out.lines.add(item);
    }

    if (out.lines.isEmpty) out.warnings.add('no_lines');
    final lt = out.linesTotal;
    final base = out.subtotal ?? (out.total != null ? out.total! - (out.tax ?? 0) : null);
    if (base != null && out.lines.isNotEmpty && (base - lt).abs() > 100) {
      out.warnings.add('sum_mismatch');
    }
    return out;
  }

  bool _has(String s, List<String> words) {
    final low = s.toLowerCase();
    return words.any((w) => low.contains(w.toLowerCase()));
  }

  (String, double)? _bestMatch(String name, Map<String, String> keys) {
    final k = key(name);
    if (k.isEmpty) return null;
    final toks = k.split(' ').where((t) => t.length > 1).toSet();
    String? best;
    var bestScore = 0.0;
    keys.forEach((id, pk) {
      if (pk == k) {
        best = id;
        bestScore = 1;
        return;
      }
      final pt = pk.split(' ').where((t) => t.length > 1).toSet();
      if (pt.isEmpty || toks.isEmpty) return;
      final inter = toks.intersection(pt).length;
      final score = inter / (toks.union(pt).length);
      final contain = (pk.contains(k) || k.contains(pk)) ? 0.8 : 0.0;
      final s = score > contain ? score : contain;
      if (s > bestScore) {
        bestScore = s;
        best = id;
      }
    });
    if (best != null && bestScore >= 0.5) return (best!, bestScore.clamp(0.0, 1.0));
    return null;
  }

  /// Reads one line as "name qty price total", "qty x name price", etc.
  ParsedLine? _parseItem(String line) {
    final ms = _num.allMatches(line).toList();
    if (ms.isEmpty) return null;
    // "2 x Tuna 5.00" style
    final pre = RegExp(r'^\s*(\d+(?:[.,]\d+)?)\s*[x×*]\s*(.+?)\s+(\d+(?:[.,]\d+)*)\s*$', caseSensitive: false).firstMatch(line);
    if (pre != null) {
      final q = _toDouble(pre.group(1)!)!;
      final p = _toDouble(pre.group(3)!)!;
      return ParsedLine(rawName: pre.group(2)!.trim(), qty: q, unitPrice: _cents(p), total: _cents(q * p), confidence: 0.9);
    }
    // Trailing numbers after the name. Strip a long barcode from the name part.
    final firstNumIdx = ms.first.start;
    var nameEnd = line.length;
    // Walk back from the end while tokens are numeric.
    final tokens = line.split(RegExp(r'\s+'));
    var tail = <double>[];
    var i = tokens.length - 1;
    while (i >= 0 && RegExp(r'^[\d.,]+$').hasMatch(tokens[i]) && tail.length < 4) {
      final v = _toDouble(tokens[i]);
      if (v == null) break;
      tail.insert(0, v);
      i--;
    }
    if (tail.isEmpty) {
      // Maybe the numbers come first (RTL OCR order): "total price qty name".
      tokens.clear();
      return null;
    }
    final name = tokens.sublist(0, i + 1).join(' ').replaceAll(RegExp(r'\b\d{8,14}\b'), '').replaceAll(RegExp(r'^[\d\s.\-)(]+'), '').trim();
    if (name.length < 2) return null;
    if (firstNumIdx < 0 || nameEnd < 0) return null;
    // Remove a leading row number such as "1" when 4 numbers are present.
    if (tail.length == 4) tail = tail.sublist(1);
    if (tail.length == 3) {
      final q = tail[0], p = tail[1], t = tail[2];
      final ok = (q * p - t).abs() <= (t * 0.02 + 0.02);
      return ParsedLine(rawName: name, qty: q, unitPrice: _cents(p), total: _cents(t), confidence: ok ? 1 : 0.7, note: ok ? null : 'total_mismatch');
    }
    if (tail.length == 2) {
      final a = tail[0], b = tail[1];
      // qty is usually a small whole number.
      if (a == a.roundToDouble() && a <= 999 && b > 0) {
        return ParsedLine(rawName: name, qty: a, unitPrice: _cents(b), total: _cents(a * b), confidence: 0.75);
      }
      return ParsedLine(rawName: name, qty: 1, unitPrice: _cents(a), total: _cents(b), confidence: 0.6);
    }
    final only = tail.first;
    if (only <= 0) return null;
    return ParsedLine(rawName: name, qty: 1, unitPrice: _cents(only), total: _cents(only), confidence: 0.5);
  }
}
