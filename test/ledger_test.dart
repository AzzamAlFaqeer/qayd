import 'package:flutter_test/flutter_test.dart';
import 'package:qayd/core/models.dart';
import 'package:qayd/core/seed.dart';
import 'package:qayd/core/store.dart';

Store seeded() {
  final s = Store();
  seedDemo(s, today: DateTime(2026, 12, 4));
  return s;
}

void main() {
  test('every journal entry balances and trial balance sums to zero', () {
    final s = seeded();
    expect(s.journal.length, greaterThan(500));
    for (final e in s.journal) {
      expect(e.balanced, isTrue, reason: e.memo);
    }
    final tb = s.trialBalance();
    final d = tb.fold(0, (a, r) => a + r.debit);
    final c = tb.fold(0, (a, r) => a + r.credit);
    expect(d, c);
    expect(d, greaterThan(0));
  });

  test('accounting equation holds: assets = liabilities + equity + profit', () {
    final s = seeded();
    int bal(String c) => s.balance(c);
    final assets = bal('1100') + bal('1200') + bal('1300') + bal('1400') + bal('1500');
    final liab = bal('2100') + bal('2200') + bal('2300');
    final equity = bal('3100') + bal('3200');
    expect(assets, liab + equity + s.netProfit());
  });

  test('stock on hand equals sum of stock moves and inventory ledger', () {
    final s = seeded();
    for (final p in s.products) {
      final moved = s.stockMoves
          .where((m) => m.productId == p.id)
          .fold(0.0, (a, m) => a + m.qty);
      expect(moved, closeTo(p.stock, 1e-6), reason: p.name);
      expect(p.stock, greaterThanOrEqualTo(0));
    }
    // Ledger inventory vs valuation at average cost differs only by rounding.
    final diff = (s.balance('1400') - s.inventoryValue).abs();
    expect(diff, lessThan(s.products.length * 60 * 3 + 5000));
  });

  test('party balances come from the ledger', () {
    final s = seeded();
    final custSum = s.parties
        .where((p) => p.type == 'customer')
        .fold(0, (a, p) => a + s.partyBalance(p));
    expect(custSum, s.totalReceivables);
    final suppSum = s.parties
        .where((p) => p.type == 'supplier')
        .fold(0, (a, p) => a + s.partyBalance(p));
    expect(suppSum, s.totalPayables);
  });

  test('sale posts revenue, VAT, COGS and reduces stock', () {
    final s = Store();
    s.settings.vatRate = 15;
    final p = Product(
        id: s.newProductId(), name: 'Tea', cost: 500, price: 1000, stock: 0);
    s.saveProduct(p);
    s.openingBalances(cash: 100000);
    s.openingStock(p, 10);
    final inv = s.addSale(lines: [
      InvoiceLine(productId: p.id, name: p.name, qty: 2, unitPrice: 1000)
    ]);
    expect(inv.total, 2300);
    expect(p.stock, 8);
    expect(s.balance('4100'), 2000);
    expect(s.balance('2200'), 300);
    expect(s.balance('5100'), 1000);
    expect(s.netProfit(), 1000);
    expect(s.trialBalance().fold(0, (a, r) => a + r.debit - r.credit), 0);
  });

  test('cannot oversell or sell on credit without a customer', () {
    final s = Store();
    final p = Product(id: s.newProductId(), name: 'X', cost: 1, price: 2, stock: 1);
    s.saveProduct(p);
    expect(
        () => s.addSale(lines: [
              InvoiceLine(productId: p.id, name: 'X', qty: 5, unitPrice: 2)
            ]),
        throwsA(isA<StockError>()));
    expect(
        () => s.addSale(
            method: 'credit',
            lines: [InvoiceLine(productId: p.id, name: 'X', qty: 1, unitPrice: 2)]),
        throwsArgumentError);
  });

  test('return reverses sale and restores stock', () {
    final s = Store();
    final p = Product(id: s.newProductId(), name: 'X', cost: 400, price: 1000, stock: 0);
    s.saveProduct(p);
    s.openingStock(p, 5);
    final inv = s.addSale(
        lines: [InvoiceLine(productId: p.id, name: 'X', qty: 3, unitPrice: 1000)]);
    s.addReturn(invoiceId: inv.id, qtyByProduct: {p.id: 1});
    expect(p.stock, 3);
    expect(s.revenue(), 2000);
    expect(
        () => s.addReturn(invoiceId: inv.id, qtyByProduct: {p.id: 5}),
        throwsArgumentError);
    expect(s.trialBalance().fold(0, (a, r) => a + r.debit - r.credit), 0);
  });

  test('weighted average cost on purchase', () {
    final s = Store();
    s.settings.vatEnabled = false;
    final sup = Party(id: s.newPartyId(), type: 'supplier', name: 'S');
    s.saveParty(sup);
    final p = Product(id: s.newProductId(), name: 'X', cost: 100, price: 200, stock: 0);
    s.saveProduct(p);
    s.openingStock(p, 10); // 10 @ 100
    s.addPurchase(partyId: sup.id, lines: [
      InvoiceLine(productId: p.id, name: 'X', qty: 10, unitPrice: 200)
    ]);
    expect(p.cost, 150);
    expect(p.stock, 20);
    expect(s.partyBalance(sup), 2000);
    s.addVoucher(type: 'payment', partyId: sup.id, amount: 500);
    expect(s.partyBalance(sup), 1500);
  });

  test('payroll deducts absences and accrues then pays', () {
    final s = Store();
    final e = Employee(id: s.newEmployeeId(), name: 'A', salary: 300000);
    s.saveEmployee(e);
    s.setAttendance(e.id, DateTime(2026, 11, 3), 'absent');
    s.setAttendance(e.id, DateTime(2026, 11, 4), 'absent');
    final runs = s.runPayroll('2026-11');
    expect(runs.single.deduction, 20000);
    expect(s.balance('2300'), 280000);
    s.payPayroll(runs.single.id);
    expect(s.balance('2300'), 0);
    expect(s.balance('1100'), -280000);
    expect(s.runPayroll('2026-11'), isEmpty); // idempotent
  });

  test('stocktake posts variance', () {
    final s = Store();
    final p = Product(id: s.newProductId(), name: 'X', cost: 100, price: 200, stock: 0);
    s.saveProduct(p);
    s.openingStock(p, 10);
    final net = s.stocktake({p.id: 8});
    expect(net, -200);
    expect(s.balance('5400'), 200);
    expect(s.balance('1400'), 800);
  });

  test('JSON round trip keeps ledger identical', () {
    final s = seeded();
    final json = s.exportJson();
    final t = Store()..loadJson(json);
    expect(t.journal.length, s.journal.length);
    expect(t.invoices.length, s.invoices.length);
    expect(t.netProfit(), s.netProfit());
    expect(t.exportJson(), json);
  });

  test('demo data looks alive', () {
    final s = seeded();
    expect(s.products.length, 34);
    expect(s.sales.length, greaterThan(300));
    expect(s.returns, isNotEmpty);
    expect(s.payroll.where((p) => p.paid), isNotEmpty);
    expect(s.netProfit(), greaterThan(0));
    expect(s.products.any((p) => p.lowStock), isTrue);
  });
}
