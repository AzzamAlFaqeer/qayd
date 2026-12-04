import 'package:flutter_test/flutter_test.dart';
import 'package:qayd/core/export.dart';
import 'helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('invoice pdf builds', () async {
    final s = demoStore();
    final inv = s.invoices.firstWhere((i) => i.kind == 'sale');
    final bytes = await buildInvoicePdf(s, inv);
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.sublist(0, 4)), '%PDF');
  });
}
