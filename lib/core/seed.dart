import 'dart:math';
import 'models.dart';
import 'store.dart';

/// Builds a realistic, fully synthetic history (about 90 days) by running the
/// same operations the UI uses, so the ledger always balances.
/// Names, phones and barcodes are invented. Nothing here is real data.
void seedDemo(Store s, {DateTime? today, int seed = 7}) {
  final rnd = Random(seed);
  final end = today ?? DateTime.now();
  final endDay = DateTime(end.year, end.month, end.day);
  const days = 92;
  final start = endDay.subtract(const Duration(days: days));
  final real = s.now;
  s.clearForSeed();
  s.settings = AppSettings(
    shopName: 'بقالة النور (عرض تجريبي)',
    currency: 'SAR',
    secondaryCurrency: 'USD',
    secondaryRate: 3.75,
    vatEnabled: true,
    vatRate: 15,
  );
  var clock = start;
  s.now = () => clock;

  // name, category, unit, cost, price, cartonFactor, cartonName, min stock, startStock
  final catalog = <List<Object>>[
    ['ماء معدني 600 مل', 'مشروبات', 'حبة', 60, 100, 24, 'كرتون', 48, 240],
    ['عصير برتقال 1 لتر', 'مشروبات', 'حبة', 280, 400, 12, 'كرتون', 24, 96],
    ['مشروب غازي 330 مل', 'مشروبات', 'علبة', 120, 200, 24, 'كرتون', 48, 192],
    ['شاي أحمر 100 كيس', 'مشروبات', 'علبة', 650, 900, 12, 'كرتون', 12, 48],
    ['قهوة عربية 250 غ', 'مشروبات', 'كيس', 1400, 1900, 10, 'كرتون', 8, 40],
    ['أرز بسمتي 5 كجم', 'أغذية', 'كيس', 2900, 3700, 4, 'كرتون', 10, 40],
    ['سكر 2 كجم', 'أغذية', 'كيس', 700, 950, 10, 'كرتون', 14, 60],
    ['زيت دوار الشمس 1.5 لتر', 'أغذية', 'عبوة', 1100, 1500, 12, 'كرتون', 14, 60],
    ['دقيق 1 كجم', 'أغذية', 'كيس', 380, 550, 10, 'كرتون', 14, 70],
    ['معكرونة 400 غ', 'أغذية', 'كيس', 250, 380, 20, 'كرتون', 20, 100],
    ['عدس أحمر 900 غ', 'أغذية', 'كيس', 420, 600, 12, 'كرتون', 12, 48],
    ['ملح طعام 700 غ', 'أغذية', 'علبة', 100, 180, 24, 'كرتون', 12, 72],
    ['تونة 185 غ', 'معلبات', 'علبة', 350, 500, 24, 'كرتون', 24, 120],
    ['فول مدمس 400 غ', 'معلبات', 'علبة', 180, 280, 24, 'كرتون', 24, 120],
    ['معجون طماطم 800 غ', 'معلبات', 'علبة', 450, 650, 12, 'كرتون', 12, 48],
    ['ذرة حلوة 340 غ', 'معلبات', 'علبة', 260, 400, 24, 'كرتون', 12, 60],
    ['حليب طويل الأجل 1 لتر', 'ألبان', 'علبة', 600, 800, 12, 'كرتون', 24, 120],
    ['لبنة 500 غ', 'ألبان', 'علبة', 800, 1100, 12, 'كرتون', 10, 40],
    ['جبن مثلثات 8 قطع', 'ألبان', 'علبة', 520, 750, 24, 'كرتون', 14, 72],
    ['زبادي 170 غ', 'ألبان', 'كوب', 90, 150, 24, 'كرتون', 24, 96],
    ['بيض طبق 30', 'أغذية', 'طبق', 1100, 1450, 12, 'كرتون', 10, 36],
    ['خبز صمون', 'مخبوزات', 'كيس', 150, 250, 1, 'كيس', 20, 60],
    ['كعك بالسمسم', 'مخبوزات', 'كيس', 200, 320, 1, 'كيس', 12, 36],
    ['بسكويت شاي', 'حلويات', 'علبة', 120, 200, 36, 'كرتون', 36, 144],
    ['شوكولاتة ألواح', 'حلويات', 'حبة', 150, 250, 48, 'كرتون', 48, 192],
    ['رقائق بطاطس', 'حلويات', 'كيس', 100, 175, 48, 'كرتون', 48, 192],
    ['منظف أرضيات 1 لتر', 'تنظيف', 'عبوة', 600, 900, 12, 'كرتون', 10, 36],
    ['سائل جلي 750 مل', 'تنظيف', 'عبوة', 550, 800, 12, 'كرتون', 10, 36],
    ['مناديل 200 ورقة', 'تنظيف', 'علبة', 280, 400, 24, 'كرتون', 24, 96],
    ['مسحوق غسيل 3 كجم', 'تنظيف', 'كيس', 1500, 2100, 4, 'كرتون', 8, 28],
    ['شامبو 400 مل', 'عناية شخصية', 'عبوة', 900, 1350, 12, 'كرتون', 10, 36],
    ['معجون أسنان', 'عناية شخصية', 'حبة', 400, 600, 24, 'كرتون', 14, 72],
    ['صابون يدين 500 مل', 'عناية شخصية', 'عبوة', 420, 650, 12, 'كرتون', 10, 48],
    ['دفتر 80 ورقة', 'قرطاسية', 'حبة', 250, 400, 40, 'كرتون', 20, 80],
  ];

  final slowNames = {'قهوة عربية 250 غ', 'ذرة حلوة 340 غ', 'دفتر 80 ورقة'};
  var barcodeSeq = 1;
  for (final c in catalog) {
    final ext = <ProductUnit>[];
    final factor = (c[5] as int).toDouble();
    if (factor > 1) {
      ext.add(ProductUnit(c[6] as String, factor, ((c[4] as int) * 1.2 * factor * 0.96 / 5).round() * 5));
    }
    s.products.add(Product(
      id: s.newProductId(),
      name: c[0] as String,
      sku: 'P-${barcodeSeq.toString().padLeft(4, '0')}',
      barcode: '200000000${(barcodeSeq++).toString().padLeft(4, '0')}',
      category: c[1] as String,
      baseUnit: c[2] as String,
      cost: c[3] as int,
      price: ((c[4] as int) * 1.2 / 5).round() * 5,
      minStock: (c[7] as int).toDouble(),
      extraUnits: ext,
    ));
  }

  const custNames = [
    'أبو سعد', 'أم ريان', 'مطعم السرايا', 'مقهى الواحة', 'شركة الندى للتجارة',
    'خالد العتيبي', 'مخبز الريف', 'مدرسة الأمل', 'سارة المطيري', 'بقالة الحي',
  ];
  const suppNames = [
    'مؤسسة الجود للتوريد', 'شركة المنهل للمواد الغذائية', 'تاجر الجملة الأول',
    'مصنع الألبان الوطني', 'موزع المنظفات الحديث',
  ];
  var ph = 100;
  for (final n in custNames) {
    s.parties.add(Party(
        id: s.newPartyId(),
        type: 'customer',
        name: n,
        phone: '050 000 0${ph++}',
        creditLimit: 500000));
  }
  for (final n in suppNames) {
    s.parties.add(Party(
        id: s.newPartyId(),
        type: 'supplier',
        name: n,
        phone: '011 000 0${ph++}'));
  }
  final customers = s.parties.where((p) => p.type == 'customer').toList();
  final suppliers = s.parties.where((p) => p.type == 'supplier').toList();

  final staff = [
    ['منصور الحربي', 'أمين مخزن', 330000],
    ['فهد الدوسري', 'كاشير', 280000],
    ['نورة القحطاني', 'محاسبة', 420000],
    ['ياسر الشمري', 'عامل توصيل', 220000],
  ];
  var epn = 200;
  for (final e in staff) {
    s.employees.add(Employee(
        id: s.newEmployeeId(),
        name: e[0] as String,
        role: e[1] as String,
        phone: '055 000 0${epn++}',
        salary: e[2] as int));
  }

  // Opening capital and stock.
  s.openingBalances(cash: 6000000, bank: 4000000, date: start);
  for (final p in s.products) {
    final c = catalog[s.products.indexOf(p)];
    s.openingStock(p, ((c[8] as int) * 2).toDouble(), date: start);
  }

  // Helpers
  Product pick() {
    // Skew toward cheap staples; some products are slow movers.
    while (true) {
      final p = s.products[rnd.nextInt(s.products.length)];
      if (slowNames.contains(p.name) && rnd.nextDouble() < 0.9) continue;
      if (p.price > 1800 && rnd.nextDouble() < 0.5) continue;
      return p;
    }
  }

  InvoiceLine lineFor(Product p, double qty) => InvoiceLine(
      productId: p.id,
      name: p.name,
      qty: qty,
      unit: p.baseUnit,
      factor: 1,
      unitPrice: p.price,
      unitCost: p.cost);

  void restock(DateTime day) {
    final nearEnd = endDay.difference(day).inDays <= 12;
    final low = s.products
        .where((p) =>
            p.stock < p.minStock * 2 &&
            !(nearEnd && (p.name.startsWith('تونة') || p.name.startsWith('زبادي') || p.name.startsWith('مناديل'))))
        .toList();
    if (low.isEmpty) return;
    final bySupplier = <int, List<Product>>{};
    for (final p in low) {
      bySupplier.putIfAbsent(s.products.indexOf(p) % suppliers.length, () => []).add(p);
    }
    bySupplier.forEach((si, items) {
      final lines = <InvoiceLine>[];
      for (final p in items) {
        final c = catalog[s.products.indexOf(p)];
        final cartons = (3 + rnd.nextInt(4));
        final factor = (c[5] as int).toDouble();
        final drift = 1 + (rnd.nextDouble() - 0.4) * 0.06;
        lines.add(InvoiceLine(
          productId: p.id,
          name: p.name,
          qty: cartons.toDouble(),
          unit: factor > 1 ? c[6] as String : p.baseUnit,
          factor: factor > 1 ? factor : 1,
          unitPrice: (p.cost * (factor > 1 ? factor : 1) * drift).round(),
        ));
      }
      final tmp = s.settings.vatEnabled ? s.settings.vatRate : 0;
      final sub = lines.fold(0, (a, l) => a + l.total);
      final total = sub + (sub * tmp / 100).round();
      final method = rnd.nextDouble() < 0.7 ? 'credit' : 'cash';
      final paid = method == 'credit'
          ? (rnd.nextDouble() < 0.4 ? (total * 0.3).round() : 0)
          : total;
      s.addPurchase(
          partyId: suppliers[si].id,
          date: day.add(const Duration(hours: 9)),
          lines: lines,
          method: method,
          paid: paid);
    });
  }

  final expenseCats = ['إيجار', 'كهرباء', 'إنترنت', 'نظافة', 'صيانة', 'مواصلات', 'متفرقات'];
  final lastDebtFree = <String>{};

  for (var d = 0; d <= days; d++) {
    final day = start.add(Duration(days: d + 1));
    clock = day.add(const Duration(hours: 8));
    if (day.isAfter(endDay)) break;

    if (d % 3 == 1) restock(day);

    // Monthly fixed costs on the 1st.
    if (day.day == 1) {
      s.addExpense(
          category: 'إيجار', amount: 250000, date: day.add(const Duration(hours: 10)), box: 'bank');
    }
    if (day.day == 5) {
      s.addExpense(
          category: 'كهرباء',
          amount: 98000 + rnd.nextInt(30000),
          date: day.add(const Duration(hours: 11)));
      s.addExpense(
          category: 'إنترنت', amount: 19900, date: day.add(const Duration(hours: 11)), box: 'bank');
    }
    if (rnd.nextDouble() < 0.3) {
      final c = expenseCats[2 + rnd.nextInt(expenseCats.length - 2)];
      s.addExpense(
          category: c,
          amount: 3000 + rnd.nextInt(18000),
          date: day.add(const Duration(hours: 14)));
    }
    // Spike in the last 8 days (an insight to find).
    if (endDay.difference(day).inDays == 3) {
      s.addExpense(
          category: 'صيانة',
          amount: 60000,
          date: day.add(const Duration(hours: 13)),
          note: 'إصلاح الثلاجة');
    }

    // Sales
    final weekdayBoost = (day.weekday == DateTime.friday) ? 1.5 : (day.weekday == DateTime.thursday ? 1.25 : 1.0);
    final growth = 0.75 + 0.5 * d / days; // business grows over time
    final count = (22 * weekdayBoost * growth + rnd.nextInt(6)).round();
    for (var k = 0; k < count; k++) {
      final hour = 8 + rnd.nextInt(14);
      final when = day.add(Duration(hours: hour, minutes: rnd.nextInt(60)));
      clock = when;
      final nLines = 2 + rnd.nextInt(4);
      final lines = <InvoiceLine>[];
      final used = <String>{};
      for (var i = 0; i < nLines; i++) {
        final p = pick();
        if (!used.add(p.id)) continue;
        if (p.extraUnits.isNotEmpty && rnd.nextDouble() < 0.18) {
          final u = p.extraUnits.first;
          final q = (1 + rnd.nextInt(2)).toDouble();
          if (p.stock >= q * u.factor) {
            lines.add(InvoiceLine(
                productId: p.id,
                name: p.name,
                qty: q,
                unit: u.name,
                factor: u.factor,
                unitPrice: u.price,
                unitCost: (p.cost * u.factor).round()));
          }
          continue;
        }
        final q = (1 + rnd.nextInt(p.price < 500 ? 6 : 3)).toDouble();
        if (p.stock < q) continue;
        lines.add(lineFor(p, q));
      }
      if (lines.isEmpty) continue;
      final r = rnd.nextDouble();
      String? party;
      var method = r < 0.62 ? 'cash' : (r < 0.88 ? 'card' : 'credit');
      if (method == 'credit' || rnd.nextDouble() < 0.2) {
        party = customers[rnd.nextInt(customers.length)].id;
      }
      // Customers beyond the limit pay cash. A couple of old debts stay open.
      if (method == 'credit') {
        final c = s.party(party)!;
        if (s.partyBalance(c) > c.creditLimit) method = 'cash';
      }
      final disc = rnd.nextDouble() < 0.08 ? 100 + rnd.nextInt(300) : 0;
      try {
        s.addSale(
          partyId: party,
          date: when,
          lines: lines,
          method: method,
          discount: disc,
        );
      } catch (_) {}
    }

    // Customers settle debts now and then (never the two oldest accounts).
    if (d % 9 == 4) {
      for (final c in customers) {
        final bal = s.partyBalance(c);
        if (bal <= 0) continue;
        final idx = customers.indexOf(c);
        if (idx == 7 || idx == 3) continue; // keep an aging debt for the demo
        if (rnd.nextDouble() < 0.7) {
          final amt = rnd.nextDouble() < 0.7 ? bal : (bal * 0.5).round();
          if (amt > 0) {
            s.addVoucher(
                type: 'receipt',
                partyId: c.id,
                amount: amt,
                date: day.add(const Duration(hours: 17)),
                box: rnd.nextBool() ? 'cash' : 'bank');
            lastDebtFree.add(c.id);
          }
        }
      }
    }
    // Pay suppliers monthly-ish.
    if (d % 15 == 10) {
      for (final sp in suppliers) {
        final bal = s.partyBalance(sp);
        if (bal > 0) {
          s.addVoucher(
              type: 'payment',
              partyId: sp.id,
              amount: (bal * 0.7).round(),
              date: day.add(const Duration(hours: 16)),
              box: 'bank');
        }
      }
    }
    // An occasional return.
    if (d % 17 == 11) {
      final recent = s.sales.where((i) => day.difference(i.date).inDays <= 3).toList();
      if (recent.isNotEmpty) {
        final inv = recent[rnd.nextInt(recent.length)];
        final l = inv.lines.first;
        try {
          s.addReturn(
              invoiceId: inv.id,
              qtyByProduct: {l.productId: 1},
              refund: inv.partyId != null && inv.paid < inv.total ? 'credit' : 'cash',
              date: day.add(const Duration(hours: 18)));
        } catch (_) {}
      }
    }

    // Attendance (workdays Sat-Thu); a few absences. Payroll at month end.
    if (day.weekday != DateTime.friday && endDay.difference(day).inDays < 62) {
      for (final e in s.employees) {
        final r = rnd.nextDouble();
        s.setAttendance(e.id, day, r < 0.04 ? 'absent' : (r < 0.1 ? 'late' : 'present'));
      }
    }
    final tomorrow = day.add(const Duration(days: 1));
    if (tomorrow.day == 1 && endDay.difference(day).inDays < 62) {
      final runs = s.runPayroll(Store.monthKey(day), date: day.add(const Duration(hours: 15)));
      for (final r in runs) {
        s.payPayroll(r.id, box: 'bank', date: day.add(const Duration(hours: 16)));
      }
    }
  }

  // Late restock so the dashboard shows a couple of low-stock items.
  s.now = real;
  s.activity.clear();
  s.activity.addAll([
    ActivityLog(endDay.add(const Duration(hours: 9)), 'add', 'Demo data loaded'),
  ]);
  s.loaded = true;
  s.touch();
}
