import 'package:flutter_test/flutter_test.dart';
import 'package:qayd/core/invoice_parser.dart';
import 'helpers.dart';

void main() {
  test('parses Arabic invoice with Arabic-Indic digits', () {
    final s = demoStore();
    final p = InvoiceParser(s.products, s.parties).parse('المورد: شركة المنهل\nتاريخ ٠١-١٢-٢٠٢٦\nسكر ٢ كجم  ١٠  ٣.٥٠  ٣٥.٠٠\nالمجموع ٣٥.٠٠');
    expect(p.lines, isNotEmpty);
    expect(p.lines.first.qty, 10);
    expect(p.lines.first.total, 3500);
  });
  test('parses English invoice', () {
    final s = demoStore();
    final p = InvoiceParser(s.products, s.parties).parse('Invoice INV-77\nRice 5kg 4 44.00 176.00\nTotal 176.00');
    expect(p.lines, isNotEmpty);
    expect(p.total, 17600);
  });
}
