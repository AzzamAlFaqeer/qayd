import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'models.dart';

typedef Saver = Future<void> Function(String json);

class TrialRow {
  final Account account;
  final int debit;
  final int credit;
  const TrialRow(this.account, this.debit, this.credit);
}

class StockError implements Exception {
  final String productName;
  final double available;
  StockError(this.productName, this.available);
  @override
  String toString() => 'Insufficient stock for $productName (have $available)';
}

/// The single source of truth. Every business operation posts a balanced
/// journal entry, so reports and the trial balance are queries over the ledger.
class Store extends ChangeNotifier {
  Store({this.saver});

  Saver? saver;
  bool loaded = false;

  AppSettings settings = AppSettings();
  final List<Product> products = [];
  final List<Party> parties = [];
  final List<Invoice> invoices = [];
  final List<SalesReturn> returns = [];
  final List<Voucher> vouchers = [];
  final List<Expense> expenses = [];
  final List<Employee> employees = [];
  final List<AttendanceRecord> attendance = [];
  final List<PayrollRun> payroll = [];
  final List<JournalEntry> journal = [];
  final List<StockMove> stockMoves = [];
  final List<ActivityLog> activity = [];
  final Map<String, int> _counters = {};

  /// Clock hook so tests and seeding can control "now".
  DateTime Function() now = DateTime.now;

  // ---------------------------------------------------------------- ids
  int _next(String key) {
    final n = (_counters[key] ?? 0) + 1;
    _counters[key] = n;
    return n;
  }

  String _id(String p) => '$p${_next('id_$p')}';
  String _num(String prefix, String key) =>
      '$prefix-${_next(key).toString().padLeft(4, '0')}';

  // ---------------------------------------------------------- lookups
  Product? product(String? id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  Party? party(String? id) {
    for (final p in parties) {
      if (p.id == id) return p;
    }
    return null;
  }

  Invoice? invoice(String id) {
    for (final i in invoices) {
      if (i.id == id) return i;
    }
    return null;
  }

  Product? productByBarcode(String code) {
    final c = code.trim();
    if (c.isEmpty) return null;
    for (final p in products) {
      if (p.barcode == c || p.sku == c) return p;
    }
    return null;
  }

  Iterable<Invoice> get sales => invoices.where((i) => i.kind == 'sale');
  Iterable<Invoice> get purchases => invoices.where((i) => i.kind == 'purchase');

  // --------------------------------------------------------- journal
  JournalEntry _post(DateTime date, String memo, String refType, String? refId,
      List<JournalLine> lines) {
    final clean = lines.where((l) => l.debit != 0 || l.credit != 0).toList();
    final e = JournalEntry(
      id: _id('je'),
      seq: journal.length + 1,
      date: date,
      memo: memo,
      refType: refType,
      refId: refId,
      lines: clean,
    );
    if (!e.balanced) {
      throw StateError(
          'Unbalanced entry "$memo": ${e.totalDebit} != ${e.totalCredit}');
    }
    journal.add(e);
    return e;
  }

  String _boxAccount(String box) =>
      box == 'bank' || box == 'card' ? AccountCodes.bank : AccountCodes.cash;

  void _log(String action, String text) {
    activity.insert(0, ActivityLog(now(), action, text));
    if (activity.length > 200) activity.removeRange(200, activity.length);
  }

  // ----------------------------------------------------------- sales
  Invoice addSale({
    String? partyId,
    DateTime? date,
    required List<InvoiceLine> lines,
    int discount = 0,
    String method = 'cash',
    int? paid,
    String? note,
    bool enforceStock = true,
  }) {
    if (lines.isEmpty) throw ArgumentError('empty invoice');
    final d = date ?? now();
    // Stock check (aggregate per product).
    final need = <String, double>{};
    for (final l in lines) {
      need[l.productId] = (need[l.productId] ?? 0) + l.baseQty;
    }
    if (enforceStock) {
      need.forEach((pid, q) {
        final p = product(pid);
        if (p != null && p.stock + 1e-9 < q) throw StockError(p.name, p.stock);
      });
    }
    // Freeze the cost at sale time.
    final costed = lines.map((l) {
      final p = product(l.productId);
      final unitCost = ((p?.cost ?? l.unitCost) * l.factor).round();
      return InvoiceLine(
        productId: l.productId,
        name: l.name,
        qty: l.qty,
        unit: l.unit,
        factor: l.factor,
        unitPrice: l.unitPrice,
        unitCost: unitCost,
      );
    }).toList();
    final rate = settings.vatEnabled ? settings.vatRate : 0.0;
    var inv = Invoice(
      id: _id('inv'),
      number: _num('INV', 'n_inv'),
      kind: 'sale',
      partyId: partyId,
      partyName: party(partyId)?.name ?? '',
      date: d,
      lines: costed,
      discount: discount,
      taxRate: rate,
      paid: 0,
      method: method,
      note: note,
    );
    final total = inv.total;
    final pay = method == 'credit' ? (paid ?? 0) : (paid ?? total);
    if (pay > total) throw ArgumentError('paid exceeds total');
    final due = total - pay;
    if (due > 0 && partyId == null) {
      throw ArgumentError('credit sale needs a customer');
    }
    inv = Invoice(
      id: inv.id,
      number: inv.number,
      kind: 'sale',
      partyId: partyId,
      partyName: inv.partyName,
      date: d,
      lines: costed,
      discount: discount,
      taxRate: rate,
      paid: pay,
      method: method,
      note: note,
    );
    invoices.add(inv);
    _applyStock(costed, -1, 'sale', inv.id, d);
    _post(d, inv.number, 'sale', inv.id, [
      JournalLine(_boxAccount(method), debit: pay),
      JournalLine(AccountCodes.receivables, debit: due, partyId: partyId),
      JournalLine(AccountCodes.sales, credit: inv.net),
      JournalLine(AccountCodes.vatOutput, credit: inv.tax),
      JournalLine(AccountCodes.cogs, debit: inv.cogs),
      JournalLine(AccountCodes.inventory, credit: inv.cogs),
    ]);
    _log('add', inv.number);
    _changed();
    return inv;
  }

  void _applyStock(
      List<InvoiceLine> lines, int sign, String reason, String ref, DateTime d) {
    for (final l in lines) {
      final p = product(l.productId);
      if (p == null) continue;
      final q = sign * l.baseQty;
      p.stock += q;
      stockMoves.add(StockMove(
          id: _id('sm'),
          productId: p.id,
          qty: q,
          reason: reason,
          refId: ref,
          date: d));
    }
  }

  // -------------------------------------------------------- purchases
  Invoice addPurchase({
    required String partyId,
    DateTime? date,
    required List<InvoiceLine> lines,
    int discount = 0,
    String method = 'credit',
    int? paid,
    String? note,
  }) {
    if (lines.isEmpty) throw ArgumentError('empty invoice');
    final d = date ?? now();
    final rate = settings.vatEnabled ? settings.vatRate : 0.0;
    final tmp = Invoice(
        id: 'tmp',
        number: 'tmp',
        kind: 'purchase',
        partyName: '',
        date: d,
        lines: lines,
        discount: discount,
        taxRate: rate);
    final total = tmp.total;
    final pay = method == 'credit' ? (paid ?? 0) : (paid ?? total);
    if (pay > total) throw ArgumentError('paid exceeds total');
    final inv = Invoice(
      id: _id('pur'),
      number: _num('PUR', 'n_pur'),
      kind: 'purchase',
      partyId: partyId,
      partyName: party(partyId)?.name ?? '',
      date: d,
      lines: lines,
      discount: discount,
      taxRate: rate,
      paid: pay,
      method: method,
      note: note,
    );
    invoices.add(inv);
    // Weighted-average cost, with invoice discount spread across lines.
    final ratio = inv.subtotal == 0 ? 1.0 : inv.net / inv.subtotal;
    for (final l in lines) {
      final p = product(l.productId);
      if (p == null) continue;
      final addQty = l.baseQty;
      final unitBase = (l.unitPrice / l.factor) * ratio;
      final oldVal = p.stock * p.cost;
      final newStock = p.stock + addQty;
      p.cost = newStock <= 0
          ? unitBase.round()
          : ((oldVal + addQty * unitBase) / newStock).round();
    }
    _applyStock(lines, 1, 'purchase', inv.id, d);
    _post(d, inv.number, 'purchase', inv.id, [
      JournalLine(AccountCodes.inventory, debit: inv.net),
      JournalLine(AccountCodes.vatInput, debit: inv.tax),
      JournalLine(_boxAccount(method), credit: pay),
      JournalLine(AccountCodes.payables, credit: inv.total - pay, partyId: partyId),
    ]);
    _log('add', inv.number);
    _changed();
    return inv;
  }

  // ---------------------------------------------------------- returns
  /// Total already returned per line index of an invoice (matched by product).
  double returnedQty(String invoiceId, String productId) {
    double q = 0;
    for (final r in returns.where((r) => r.invoiceId == invoiceId)) {
      for (final l in r.lines) {
        if (l.productId == productId) q += l.qty;
      }
    }
    return q;
  }

  SalesReturn addReturn({
    required String invoiceId,
    required Map<String, double> qtyByProduct,
    String refund = 'cash',
    DateTime? date,
  }) {
    final inv = invoice(invoiceId);
    if (inv == null || inv.kind != 'sale') throw ArgumentError('bad invoice');
    final d = date ?? now();
    final lines = <InvoiceLine>[];
    qtyByProduct.forEach((pid, q) {
      if (q <= 0) return;
      final src = inv.lines.firstWhere((l) => l.productId == pid);
      final left = src.qty - returnedQty(invoiceId, pid);
      if (q > left + 1e-9) throw ArgumentError('return exceeds sold qty');
      lines.add(InvoiceLine(
          productId: pid,
          name: src.name,
          qty: q,
          unit: src.unit,
          factor: src.factor,
          unitPrice: src.unitPrice,
          unitCost: src.unitCost));
    });
    if (lines.isEmpty) throw ArgumentError('nothing to return');
    final gross = lines.fold(0, (a, l) => a + l.total);
    final ratio = inv.subtotal == 0 ? 1.0 : inv.net / inv.subtotal;
    final net = (gross * ratio).round();
    final tax = (net * inv.taxRate / 100).round();
    final cost = lines.fold(0, (a, l) => a + l.costTotal);
    if (refund == 'credit' && inv.partyId == null) {
      throw ArgumentError('credit refund needs a customer');
    }
    final r = SalesReturn(
      id: _id('ret'),
      number: _num('RET', 'n_ret'),
      invoiceId: invoiceId,
      date: d,
      lines: lines,
      refund: refund,
    );
    returns.add(r);
    _applyStock(lines, 1, 'return', r.id, d);
    _post(d, r.number, 'return', r.id, [
      JournalLine(AccountCodes.salesReturns, debit: net),
      JournalLine(AccountCodes.vatOutput, debit: tax),
      if (refund == 'credit')
        JournalLine(AccountCodes.receivables, credit: net + tax, partyId: inv.partyId)
      else
        JournalLine(AccountCodes.cash, credit: net + tax),
      JournalLine(AccountCodes.inventory, debit: cost),
      JournalLine(AccountCodes.cogs, credit: cost),
    ]);
    _log('add', r.number);
    _changed();
    return r;
  }

  int returnTotal(SalesReturn r) {
    final inv = invoice(r.invoiceId);
    final gross = r.lines.fold(0, (a, l) => a + l.total);
    if (inv == null) return gross;
    final ratio = inv.subtotal == 0 ? 1.0 : inv.net / inv.subtotal;
    final net = (gross * ratio).round();
    return net + (net * inv.taxRate / 100).round();
  }

  // --------------------------------------------------------- vouchers
  Voucher addVoucher({
    required String type, // receipt | payment
    String? partyId,
    required int amount,
    DateTime? date,
    String note = '',
    String box = 'cash',
  }) {
    if (amount <= 0) throw ArgumentError('amount must be positive');
    final d = date ?? now();
    final v = Voucher(
      id: _id('v'),
      number: _num(type == 'receipt' ? 'RV' : 'PV', 'n_$type'),
      type: type,
      partyId: partyId,
      partyName: party(partyId)?.name ?? '',
      amount: amount,
      date: d,
      note: note,
      box: box,
    );
    vouchers.add(v);
    final boxAcc = _boxAccount(box);
    if (type == 'receipt') {
      _post(d, v.number, 'receipt', v.id, [
        JournalLine(boxAcc, debit: amount),
        partyId != null
            ? JournalLine(AccountCodes.receivables, credit: amount, partyId: partyId)
            : JournalLine(AccountCodes.sales, credit: amount),
      ]);
    } else {
      _post(d, v.number, 'payment', v.id, [
        partyId != null
            ? JournalLine(AccountCodes.payables, debit: amount, partyId: partyId)
            : JournalLine(AccountCodes.opex, debit: amount),
        JournalLine(boxAcc, credit: amount),
      ]);
    }
    _log('add', v.number);
    _changed();
    return v;
  }

  // --------------------------------------------------------- expenses
  Expense addExpense({
    required String category,
    required int amount,
    DateTime? date,
    String note = '',
    String box = 'cash',
  }) {
    if (amount <= 0) throw ArgumentError('amount must be positive');
    final d = date ?? now();
    final e = Expense(
        id: _id('ex'),
        category: category,
        amount: amount,
        date: d,
        note: note,
        box: box);
    expenses.add(e);
    _post(d, category, 'expense', e.id, [
      JournalLine(AccountCodes.opex, debit: amount),
      JournalLine(_boxAccount(box), credit: amount),
    ]);
    _log('add', category);
    _changed();
    return e;
  }

  // ---------------------------------------------------------- opening
  void openingBalances({
    required int cash,
    int bank = 0,
    DateTime? date,
  }) {
    final d = date ?? now();
    _post(d, 'Opening', 'opening', null, [
      JournalLine(AccountCodes.cash, debit: cash),
      JournalLine(AccountCodes.bank, debit: bank),
      JournalLine(AccountCodes.capital, credit: cash + bank),
    ]);
    _changed();
  }

  /// Adds opening stock of a product at its current cost, funded by capital.
  void openingStock(Product p, double qty, {DateTime? date}) {
    final d = date ?? now();
    final value = (qty * p.cost).round();
    p.stock += qty;
    stockMoves.add(StockMove(
        id: _id('sm'),
        productId: p.id,
        qty: qty,
        reason: 'opening',
        date: d));
    _post(d, 'Opening stock ${p.name}', 'opening', null, [
      JournalLine(AccountCodes.inventory, debit: value),
      JournalLine(AccountCodes.capital, credit: value),
    ]);
    _changed();
  }

  // --------------------------------------------------------- stocktake
  /// Applies counted quantities; posts the variance against 5400.
  int stocktake(Map<String, double> counted, {DateTime? date}) {
    final d = date ?? now();
    var net = 0;
    counted.forEach((pid, c) {
      final p = product(pid);
      if (p == null) return;
      final diff = c - p.stock;
      if (diff.abs() < 1e-9) return;
      net += (diff * p.cost).round();
      p.stock = c;
      stockMoves.add(StockMove(
          id: _id('sm'),
          productId: pid,
          qty: diff,
          reason: 'adjust',
          date: d));
    });
    if (net != 0) {
      _post(d, 'Stocktake', 'adjust', null, [
        JournalLine(AccountCodes.inventory, debit: net > 0 ? net : 0, credit: net < 0 ? -net : 0),
        JournalLine(AccountCodes.stockAdjust, debit: net < 0 ? -net : 0, credit: net > 0 ? net : 0),
      ]);
    }
    _log('edit', 'stocktake');
    _changed();
    return net;
  }

  // ----------------------------------------------------------- payroll
  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static String monthKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';

  void setAttendance(String employeeId, DateTime day, String status) {
    final k = dayKey(day);
    attendance.removeWhere((a) => a.employeeId == employeeId && a.day == k);
    attendance.add(AttendanceRecord(employeeId, k, status));
    _changed();
  }

  String? attendanceOf(String employeeId, DateTime day) {
    final k = dayKey(day);
    for (final a in attendance) {
      if (a.employeeId == employeeId && a.day == k) return a.status;
    }
    return null;
  }

  int absentDays(String employeeId, String month) => attendance
      .where((a) =>
          a.employeeId == employeeId &&
          a.status == 'absent' &&
          a.day.startsWith(month))
      .length;

  /// Creates payroll rows for the month and accrues salaries. Idempotent.
  List<PayrollRun> runPayroll(String month, {DateTime? date}) {
    final parts = month.split('-');
    final y = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final d = date ?? DateTime(y, m + 1, 0, 12);
    final created = <PayrollRun>[];
    for (final e in employees) {
      if (payroll.any((p) => p.employeeId == e.id && p.month == month)) continue;
      final ded = (e.salary / 30 * absentDays(e.id, month)).round();
      final run = PayrollRun(
          id: _id('pr'),
          month: month,
          employeeId: e.id,
          gross: e.salary,
          deduction: ded > e.salary ? e.salary : ded);
      payroll.add(run);
      created.add(run);
      _post(d, 'Payroll $month ${e.name}', 'payroll', run.id, [
        JournalLine(AccountCodes.salaries, debit: run.net),
        JournalLine(AccountCodes.accruedSalaries, credit: run.net),
      ]);
    }
    if (created.isNotEmpty) _log('add', 'payroll $month');
    _changed();
    return created;
  }

  void payPayroll(String runId, {String box = 'cash', DateTime? date}) {
    final i = payroll.indexWhere((p) => p.id == runId);
    if (i < 0 || payroll[i].paid) return;
    final run = payroll[i];
    final d = date ?? now();
    payroll[i] = run.markPaid();
    _post(d, 'Pay salary ${run.month}', 'payroll_pay', run.id, [
      JournalLine(AccountCodes.accruedSalaries, debit: run.net),
      JournalLine(_boxAccount(box), credit: run.net),
    ]);
    _changed();
  }

  // ------------------------------------------------------- master data
  Product saveProduct(Product p) {
    final i = products.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      products[i] = p;
      _log('edit', p.name);
    } else {
      products.add(p);
      _log('add', p.name);
    }
    _changed();
    return p;
  }

  String newProductId() => _id('p');
  String newPartyId() => _id('pt');
  String newEmployeeId() => _id('emp');

  void saveParty(Party p) {
    final i = parties.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      parties[i] = p;
      _log('edit', p.name);
    } else {
      parties.add(p);
      _log('add', p.name);
    }
    _changed();
  }

  void saveEmployee(Employee e) {
    final i = employees.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      employees[i] = e;
      _log('edit', e.name);
    } else {
      employees.add(e);
      _log('add', e.name);
    }
    _changed();
  }

  void updateSettings(void Function(AppSettings s) f) {
    f(settings);
    _changed();
  }

  // ------------------------------------------------------- ledger reads
  bool _in(DateTime d, DateTime? from, DateTime? to) =>
      (from == null || !d.isBefore(from)) && (to == null || d.isBefore(to));

  /// Natural-side balance of an account (debit-nature: D-C, else C-D).
  int balance(String code, {DateTime? from, DateTime? to, String? partyId}) {
    var d = 0, c = 0;
    for (final e in journal) {
      if (!_in(e.date, from, to)) continue;
      for (final l in e.lines) {
        if (l.account != code) continue;
        if (partyId != null && l.partyId != partyId) continue;
        d += l.debit;
        c += l.credit;
      }
    }
    return accountByCode(code).debitNature ? d - c : c - d;
  }

  List<TrialRow> trialBalance({DateTime? to}) {
    final rows = <TrialRow>[];
    for (final a in chartOfAccounts) {
      var d = 0, c = 0;
      for (final e in journal) {
        if (to != null && !e.date.isBefore(to)) continue;
        for (final l in e.lines) {
          if (l.account == a.code) {
            d += l.debit;
            c += l.credit;
          }
        }
      }
      final net = d - c;
      rows.add(TrialRow(a, net > 0 ? net : 0, net < 0 ? -net : 0));
    }
    return rows;
  }

  /// Customer: they owe us (positive). Supplier: we owe them (positive).
  int partyBalance(Party p) => p.type == 'customer'
      ? balance(AccountCodes.receivables, partyId: p.id)
      : balance(AccountCodes.payables, partyId: p.id);

  int get totalReceivables => balance(AccountCodes.receivables);
  int get totalPayables => balance(AccountCodes.payables);
  int get cashBalance => balance(AccountCodes.cash);
  int get bankBalance => balance(AccountCodes.bank);
  int get inventoryValue =>
      products.fold(0, (a, p) => a + (p.stock * p.cost).round());
  int get inventorySellValue =>
      products.fold(0, (a, p) => a + (p.stock * p.price).round());

  // --- period profit and loss from the ledger
  // 4200 is a contra-revenue account: its natural (credit) balance is negative.
  int revenue({DateTime? from, DateTime? to}) =>
      balance(AccountCodes.sales, from: from, to: to) +
      balance(AccountCodes.salesReturns, from: from, to: to);
  int costOfGoods({DateTime? from, DateTime? to}) =>
      balance(AccountCodes.cogs, from: from, to: to);
  int operatingExpenses({DateTime? from, DateTime? to}) =>
      balance(AccountCodes.opex, from: from, to: to) +
      balance(AccountCodes.salaries, from: from, to: to) +
      balance(AccountCodes.stockAdjust, from: from, to: to);
  int grossProfit({DateTime? from, DateTime? to}) =>
      revenue(from: from, to: to) - costOfGoods(from: from, to: to);
  int netProfit({DateTime? from, DateTime? to}) =>
      grossProfit(from: from, to: to) - operatingExpenses(from: from, to: to);

  // ---------------------------------------------------- sales summaries
  List<Invoice> salesBetween(DateTime from, DateTime to) =>
      sales.where((i) => _in(i.date, from, to)).toList();

  int salesTotal(DateTime from, DateTime to) =>
      salesBetween(from, to).fold(0, (a, i) => a + i.total);

  // -------------------------------------------------------- persistence
  Map<String, dynamic> toJson() => {
        'v': 1,
        'settings': settings.toJson(),
        'products': products.map((e) => e.toJson()).toList(),
        'parties': parties.map((e) => e.toJson()).toList(),
        'invoices': invoices.map((e) => e.toJson()).toList(),
        'returns': returns.map((e) => e.toJson()).toList(),
        'vouchers': vouchers.map((e) => e.toJson()).toList(),
        'expenses': expenses.map((e) => e.toJson()).toList(),
        'employees': employees.map((e) => e.toJson()).toList(),
        'attendance': attendance.map((e) => e.toJson()).toList(),
        'payroll': payroll.map((e) => e.toJson()).toList(),
        'journal': journal.map((e) => e.toJson()).toList(),
        'stockMoves': stockMoves.map((e) => e.toJson()).toList(),
        'activity': activity.map((e) => e.toJson()).toList(),
        'counters': _counters,
      };

  String exportJson() => jsonEncode(toJson());

  void _clear() {
    products.clear();
    parties.clear();
    invoices.clear();
    returns.clear();
    vouchers.clear();
    expenses.clear();
    employees.clear();
    attendance.clear();
    payroll.clear();
    journal.clear();
    stockMoves.clear();
    activity.clear();
    _counters.clear();
  }

  void loadJson(String text) {
    final j = jsonDecode(text) as Map<String, dynamic>;
    List<Map<String, dynamic>> list(String k) =>
        ((j[k] ?? []) as List).map((e) => Map<String, dynamic>.from(e)).toList();
    _clear();
    settings = AppSettings.fromJson(Map<String, dynamic>.from(j['settings'] ?? {}));
    products.addAll(list('products').map(Product.fromJson));
    parties.addAll(list('parties').map(Party.fromJson));
    invoices.addAll(list('invoices').map(Invoice.fromJson));
    returns.addAll(list('returns').map(SalesReturn.fromJson));
    vouchers.addAll(list('vouchers').map(Voucher.fromJson));
    expenses.addAll(list('expenses').map(Expense.fromJson));
    employees.addAll(list('employees').map(Employee.fromJson));
    attendance.addAll(list('attendance').map(AttendanceRecord.fromJson));
    payroll.addAll(list('payroll').map(PayrollRun.fromJson));
    journal.addAll(list('journal').map(JournalEntry.fromJson));
    stockMoves.addAll(list('stockMoves').map(StockMove.fromJson));
    activity.addAll(list('activity').map(ActivityLog.fromJson));
    ((j['counters'] ?? {}) as Map)
        .forEach((k, v) => _counters[k as String] = v as int);
    loaded = true;
    notifyListeners();
  }

  /// Wipes everything and keeps only settings (factory reset).
  void resetAll() {
    _clear();
    _log('delete', 'reset');
    _changed();
  }

  void clearForSeed() => _clear();

  bool _saveQueued = false;
  void _changed() {
    notifyListeners();
    if (saver == null || _saveQueued) return;
    _saveQueued = true;
    Future.delayed(const Duration(milliseconds: 400), () async {
      _saveQueued = false;
      try {
        await saver!(exportJson());
      } catch (e) {
        debugPrint('save failed: $e');
      }
    });
  }

  /// Call after seed or bulk edits.
  void touch() => _changed();
}
