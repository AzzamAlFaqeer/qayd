// Core data models. All money values are integers in minor units (cents).
// Quantities are doubles (base units) so weighed goods work.

class Account {
  final String code;
  final String type; // asset, liability, equity, revenue, expense
  final String nameAr;
  final String nameEn;
  const Account(this.code, this.type, this.nameAr, this.nameEn);

  /// Normal balance side: assets and expenses are debit-natured.
  bool get debitNature => type == 'asset' || type == 'expense';
}

class AccountCodes {
  static const cash = '1100';
  static const bank = '1200';
  static const receivables = '1300';
  static const inventory = '1400';
  static const vatInput = '1500';
  static const payables = '2100';
  static const vatOutput = '2200';
  static const accruedSalaries = '2300';
  static const capital = '3100';
  static const retained = '3200';
  static const sales = '4100';
  static const salesReturns = '4200';
  static const cogs = '5100';
  static const opex = '5200';
  static const salaries = '5300';
  static const stockAdjust = '5400';
}

const List<Account> chartOfAccounts = [
  Account('1100', 'asset', 'الصندوق', 'Cash on hand'),
  Account('1200', 'asset', 'البنك والبطاقات', 'Bank and cards'),
  Account('1300', 'asset', 'ذمم العملاء', 'Accounts receivable'),
  Account('1400', 'asset', 'المخزون', 'Inventory'),
  Account('1500', 'asset', 'ضريبة المدخلات', 'Input VAT'),
  Account('2100', 'liability', 'ذمم الموردين', 'Accounts payable'),
  Account('2200', 'liability', 'ضريبة المخرجات', 'Output VAT'),
  Account('2300', 'liability', 'رواتب مستحقة', 'Accrued salaries'),
  Account('3100', 'equity', 'رأس المال', 'Capital'),
  Account('3200', 'equity', 'أرباح مرحّلة', 'Retained earnings'),
  Account('4100', 'revenue', 'إيرادات المبيعات', 'Sales revenue'),
  Account('4200', 'revenue', 'مردودات المبيعات', 'Sales returns'),
  Account('5100', 'expense', 'تكلفة البضاعة المباعة', 'Cost of goods sold'),
  Account('5200', 'expense', 'مصروفات تشغيلية', 'Operating expenses'),
  Account('5300', 'expense', 'الرواتب والأجور', 'Salaries and wages'),
  Account('5400', 'expense', 'فروقات الجرد', 'Stock adjustments'),
];

Account accountByCode(String code) =>
    chartOfAccounts.firstWhere((a) => a.code == code);

class ProductUnit {
  final String name;
  final double factor; // how many base units
  final int price; // price per this unit
  const ProductUnit(this.name, this.factor, this.price);
  Map<String, dynamic> toJson() =>
      {'name': name, 'factor': factor, 'price': price};
  factory ProductUnit.fromJson(Map<String, dynamic> j) => ProductUnit(
      j['name'] as String, (j['factor'] as num).toDouble(), j['price'] as int);
}

class Product {
  final String id;
  String name;
  String sku;
  String barcode;
  String category;
  String baseUnit;
  int cost; // average cost per base unit
  int price; // sale price per base unit
  double stock;
  double minStock;
  List<ProductUnit> extraUnits;
  String? expiry; // yyyy-mm-dd, optional
  Product({
    required this.id,
    required this.name,
    this.sku = '',
    this.barcode = '',
    this.category = '',
    this.baseUnit = 'pc',
    this.cost = 0,
    this.price = 0,
    this.stock = 0,
    this.minStock = 0,
    this.extraUnits = const [],
    this.expiry,
  });
  bool get lowStock => stock <= minStock;
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sku': sku,
        'barcode': barcode,
        'category': category,
        'baseUnit': baseUnit,
        'cost': cost,
        'price': price,
        'stock': stock,
        'minStock': minStock,
        'units': extraUnits.map((e) => e.toJson()).toList(),
        'expiry': expiry,
      };
  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: j['id'] as String,
        name: j['name'] as String,
        sku: (j['sku'] ?? '') as String,
        barcode: (j['barcode'] ?? '') as String,
        category: (j['category'] ?? '') as String,
        baseUnit: (j['baseUnit'] ?? 'pc') as String,
        cost: j['cost'] as int,
        price: j['price'] as int,
        stock: (j['stock'] as num).toDouble(),
        minStock: (j['minStock'] as num).toDouble(),
        extraUnits: ((j['units'] ?? []) as List)
            .map((e) => ProductUnit.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        expiry: j['expiry'] as String?,
      );
}

class Party {
  final String id;
  String type; // customer | supplier
  String name;
  String phone;
  int creditLimit;
  Party(
      {required this.id,
      required this.type,
      required this.name,
      this.phone = '',
      this.creditLimit = 0});
  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'name': name,
        'phone': phone,
        'creditLimit': creditLimit,
      };
  factory Party.fromJson(Map<String, dynamic> j) => Party(
        id: j['id'] as String,
        type: j['type'] as String,
        name: j['name'] as String,
        phone: (j['phone'] ?? '') as String,
        creditLimit: (j['creditLimit'] ?? 0) as int,
      );
}

class InvoiceLine {
  final String productId;
  final String name;
  final double qty; // in sold unit
  final String unit;
  final double factor; // base units per sold unit
  final int unitPrice; // per sold unit
  final int unitCost; // per sold unit (cost at sale time)
  const InvoiceLine({
    required this.productId,
    required this.name,
    required this.qty,
    this.unit = '',
    this.factor = 1,
    required this.unitPrice,
    this.unitCost = 0,
  });
  double get baseQty => qty * factor;
  int get total => (qty * unitPrice).round();
  int get costTotal => (qty * unitCost).round();
  Map<String, dynamic> toJson() => {
        'p': productId,
        'n': name,
        'q': qty,
        'u': unit,
        'f': factor,
        'up': unitPrice,
        'uc': unitCost,
      };
  factory InvoiceLine.fromJson(Map<String, dynamic> j) => InvoiceLine(
        productId: j['p'] as String,
        name: j['n'] as String,
        qty: (j['q'] as num).toDouble(),
        unit: (j['u'] ?? '') as String,
        factor: (j['f'] as num).toDouble(),
        unitPrice: j['up'] as int,
        unitCost: (j['uc'] ?? 0) as int,
      );
}

class Invoice {
  final String id;
  final String number; // INV-0001 / PUR-0001
  final String kind; // sale | purchase
  final String? partyId;
  final String partyName;
  final DateTime date;
  final List<InvoiceLine> lines;
  final int discount;
  final double taxRate; // percent
  final int paid; // paid at creation (later payments are vouchers)
  final String method; // cash | card | credit
  final String? note;
  const Invoice({
    required this.id,
    required this.number,
    required this.kind,
    this.partyId,
    required this.partyName,
    required this.date,
    required this.lines,
    this.discount = 0,
    this.taxRate = 0,
    this.paid = 0,
    this.method = 'cash',
    this.note,
  });
  int get subtotal => lines.fold(0, (a, l) => a + l.total);
  int get net => subtotal - discount;
  int get tax => (net * taxRate / 100).round();
  int get total => net + tax;
  int get cogs => lines.fold(0, (a, l) => a + l.costTotal);
  int get profit => net - cogs;
  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'kind': kind,
        'partyId': partyId,
        'partyName': partyName,
        'date': date.toIso8601String(),
        'lines': lines.map((e) => e.toJson()).toList(),
        'discount': discount,
        'taxRate': taxRate,
        'paid': paid,
        'method': method,
        'note': note,
      };
  factory Invoice.fromJson(Map<String, dynamic> j) => Invoice(
        id: j['id'] as String,
        number: j['number'] as String,
        kind: j['kind'] as String,
        partyId: j['partyId'] as String?,
        partyName: (j['partyName'] ?? '') as String,
        date: DateTime.parse(j['date'] as String),
        lines: (j['lines'] as List)
            .map((e) => InvoiceLine.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        discount: (j['discount'] ?? 0) as int,
        taxRate: (j['taxRate'] as num? ?? 0).toDouble(),
        paid: (j['paid'] ?? 0) as int,
        method: (j['method'] ?? 'cash') as String,
        note: j['note'] as String?,
      );
}

class SalesReturn {
  final String id;
  final String number; // RET-0001
  final String invoiceId;
  final DateTime date;
  final List<InvoiceLine> lines;
  final String refund; // cash | credit (reduce customer balance)
  const SalesReturn({
    required this.id,
    required this.number,
    required this.invoiceId,
    required this.date,
    required this.lines,
    this.refund = 'cash',
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'invoiceId': invoiceId,
        'date': date.toIso8601String(),
        'lines': lines.map((e) => e.toJson()).toList(),
        'refund': refund,
      };
  factory SalesReturn.fromJson(Map<String, dynamic> j) => SalesReturn(
        id: j['id'] as String,
        number: j['number'] as String,
        invoiceId: j['invoiceId'] as String,
        date: DateTime.parse(j['date'] as String),
        lines: (j['lines'] as List)
            .map((e) => InvoiceLine.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
        refund: (j['refund'] ?? 'cash') as String,
      );
}

class Voucher {
  final String id;
  final String number; // RV-0001 / PV-0001
  final String type; // receipt | payment
  final String? partyId;
  final String partyName;
  final int amount;
  final DateTime date;
  final String note;
  final String box; // cash | bank
  const Voucher({
    required this.id,
    required this.number,
    required this.type,
    this.partyId,
    this.partyName = '',
    required this.amount,
    required this.date,
    this.note = '',
    this.box = 'cash',
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        'number': number,
        'type': type,
        'partyId': partyId,
        'partyName': partyName,
        'amount': amount,
        'date': date.toIso8601String(),
        'note': note,
        'box': box,
      };
  factory Voucher.fromJson(Map<String, dynamic> j) => Voucher(
        id: j['id'] as String,
        number: j['number'] as String,
        type: j['type'] as String,
        partyId: j['partyId'] as String?,
        partyName: (j['partyName'] ?? '') as String,
        amount: j['amount'] as int,
        date: DateTime.parse(j['date'] as String),
        note: (j['note'] ?? '') as String,
        box: (j['box'] ?? 'cash') as String,
      );
}

class Expense {
  final String id;
  final String category;
  final int amount;
  final DateTime date;
  final String note;
  final String box;
  const Expense({
    required this.id,
    required this.category,
    required this.amount,
    required this.date,
    this.note = '',
    this.box = 'cash',
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category,
        'amount': amount,
        'date': date.toIso8601String(),
        'note': note,
        'box': box,
      };
  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
        id: j['id'] as String,
        category: j['category'] as String,
        amount: j['amount'] as int,
        date: DateTime.parse(j['date'] as String),
        note: (j['note'] ?? '') as String,
        box: (j['box'] ?? 'cash') as String,
      );
}

class Employee {
  final String id;
  String name;
  String role;
  String phone;
  int salary; // monthly
  Employee(
      {required this.id,
      required this.name,
      this.role = '',
      this.phone = '',
      this.salary = 0});
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'role': role,
        'phone': phone,
        'salary': salary,
      };
  factory Employee.fromJson(Map<String, dynamic> j) => Employee(
        id: j['id'] as String,
        name: j['name'] as String,
        role: (j['role'] ?? '') as String,
        phone: (j['phone'] ?? '') as String,
        salary: j['salary'] as int,
      );
}

class AttendanceRecord {
  final String employeeId;
  final String day; // yyyy-mm-dd
  final String status; // present | absent | late | leave
  const AttendanceRecord(this.employeeId, this.day, this.status);
  Map<String, dynamic> toJson() => {'e': employeeId, 'd': day, 's': status};
  factory AttendanceRecord.fromJson(Map<String, dynamic> j) =>
      AttendanceRecord(j['e'] as String, j['d'] as String, j['s'] as String);
}

class PayrollRun {
  final String id;
  final String month; // yyyy-mm
  final String employeeId;
  final int gross;
  final int deduction;
  final bool paid;
  const PayrollRun({
    required this.id,
    required this.month,
    required this.employeeId,
    required this.gross,
    required this.deduction,
    this.paid = false,
  });
  int get net => gross - deduction;
  PayrollRun markPaid() => PayrollRun(
      id: id,
      month: month,
      employeeId: employeeId,
      gross: gross,
      deduction: deduction,
      paid: true);
  Map<String, dynamic> toJson() => {
        'id': id,
        'month': month,
        'employeeId': employeeId,
        'gross': gross,
        'deduction': deduction,
        'paid': paid,
      };
  factory PayrollRun.fromJson(Map<String, dynamic> j) => PayrollRun(
        id: j['id'] as String,
        month: j['month'] as String,
        employeeId: j['employeeId'] as String,
        gross: j['gross'] as int,
        deduction: j['deduction'] as int,
        paid: (j['paid'] ?? false) as bool,
      );
}

class JournalLine {
  final String account;
  final int debit;
  final int credit;
  final String? partyId;
  const JournalLine(this.account, {this.debit = 0, this.credit = 0, this.partyId});
  Map<String, dynamic> toJson() =>
      {'a': account, 'd': debit, 'c': credit, 'p': partyId};
  factory JournalLine.fromJson(Map<String, dynamic> j) => JournalLine(
        j['a'] as String,
        debit: j['d'] as int,
        credit: j['c'] as int,
        partyId: j['p'] as String?,
      );
}

class JournalEntry {
  final String id;
  final int seq;
  final DateTime date;
  final String memo;
  final String refType; // sale, purchase, receipt, payment, expense, payroll, return, adjust, opening
  final String? refId;
  final List<JournalLine> lines;
  const JournalEntry({
    required this.id,
    required this.seq,
    required this.date,
    required this.memo,
    required this.refType,
    this.refId,
    required this.lines,
  });
  int get totalDebit => lines.fold(0, (a, l) => a + l.debit);
  int get totalCredit => lines.fold(0, (a, l) => a + l.credit);
  bool get balanced => totalDebit == totalCredit;
  Map<String, dynamic> toJson() => {
        'id': id,
        'seq': seq,
        'date': date.toIso8601String(),
        'memo': memo,
        'refType': refType,
        'refId': refId,
        'lines': lines.map((e) => e.toJson()).toList(),
      };
  factory JournalEntry.fromJson(Map<String, dynamic> j) => JournalEntry(
        id: j['id'] as String,
        seq: j['seq'] as int,
        date: DateTime.parse(j['date'] as String),
        memo: (j['memo'] ?? '') as String,
        refType: j['refType'] as String,
        refId: j['refId'] as String?,
        lines: (j['lines'] as List)
            .map((e) => JournalLine.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class StockMove {
  final String id;
  final String productId;
  final double qty; // signed, base units
  final String reason; // sale, purchase, return, adjust, opening
  final String? refId;
  final DateTime date;
  const StockMove({
    required this.id,
    required this.productId,
    required this.qty,
    required this.reason,
    this.refId,
    required this.date,
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        'p': productId,
        'q': qty,
        'r': reason,
        'ref': refId,
        'd': date.toIso8601String(),
      };
  factory StockMove.fromJson(Map<String, dynamic> j) => StockMove(
        id: j['id'] as String,
        productId: j['p'] as String,
        qty: (j['q'] as num).toDouble(),
        reason: j['r'] as String,
        refId: j['ref'] as String?,
        date: DateTime.parse(j['d'] as String),
      );
}

class ActivityLog {
  final DateTime at;
  final String action; // add | edit | delete | backup | import
  final String text;
  const ActivityLog(this.at, this.action, this.text);
  Map<String, dynamic> toJson() =>
      {'at': at.toIso8601String(), 'a': action, 't': text};
  factory ActivityLog.fromJson(Map<String, dynamic> j) => ActivityLog(
      DateTime.parse(j['at'] as String), j['a'] as String, j['t'] as String);
}

class AppSettings {
  String shopName;
  String lang; // ar | en
  String theme; // light | dark | system
  String currency; // SAR, IQD, USD, AED, EGP ...
  String secondaryCurrency;
  double secondaryRate; // 1 secondary = x base? stored as: base per 1 secondary
  bool vatEnabled;
  double vatRate;
  String pin; // empty = off
  bool latinDigits;
  String invoiceFooter;
  AppSettings({
    this.shopName = 'متجر قيد التجريبي',
    this.lang = 'ar',
    this.theme = 'light',
    this.currency = 'SAR',
    this.secondaryCurrency = 'USD',
    this.secondaryRate = 3.75,
    this.vatEnabled = true,
    this.vatRate = 15,
    this.pin = '',
    this.latinDigits = true,
    this.invoiceFooter = 'شكراً لتعاملكم معنا',
  });
  Map<String, dynamic> toJson() => {
        'shopName': shopName,
        'lang': lang,
        'theme': theme,
        'currency': currency,
        'secondaryCurrency': secondaryCurrency,
        'secondaryRate': secondaryRate,
        'vatEnabled': vatEnabled,
        'vatRate': vatRate,
        'pin': pin,
        'latinDigits': latinDigits,
        'invoiceFooter': invoiceFooter,
      };
  factory AppSettings.fromJson(Map<String, dynamic> j) {
    final d = AppSettings();
    return AppSettings(
      shopName: (j['shopName'] ?? d.shopName) as String,
      lang: (j['lang'] ?? d.lang) as String,
      theme: (j['theme'] ?? d.theme) as String,
      currency: (j['currency'] ?? d.currency) as String,
      secondaryCurrency: (j['secondaryCurrency'] ?? d.secondaryCurrency) as String,
      secondaryRate: (j['secondaryRate'] as num? ?? d.secondaryRate).toDouble(),
      vatEnabled: (j['vatEnabled'] ?? d.vatEnabled) as bool,
      vatRate: (j['vatRate'] as num? ?? d.vatRate).toDouble(),
      pin: (j['pin'] ?? '') as String,
      latinDigits: (j['latinDigits'] ?? true) as bool,
      invoiceFooter: (j['invoiceFooter'] ?? d.invoiceFooter) as String,
    );
  }
}
