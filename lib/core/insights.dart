import 'format.dart';
import 'models.dart';
import 'store.dart';

enum Severity { good, info, warn }

class Insight {
  final Severity severity;
  final String title;
  final String body;
  final String? route; // 'inventory', 'parties', 'expenses', 'reports'
  const Insight(this.severity, this.title, this.body, {this.route});
}

class AgingBucket {
  final String customerId;
  final int d0; // 0-30 days
  final int d31; // 31-60
  final int d61; // 61-90
  final int d90; // 90+
  const AgingBucket(this.customerId, this.d0, this.d31, this.d61, this.d90);
  int get total => d0 + d31 + d61 + d90;
}

class DayPoint {
  final DateTime day;
  final int value;
  const DayPoint(this.day, this.value);
}

/// Pure analytics over the store. No UI, easy to test.
class Analytics {
  Analytics(this.s, {DateTime? today})
      : today = startOfDay(today ?? s.now());
  final Store s;
  final DateTime today;

  DateTime daysAgo(int n) => today.subtract(Duration(days: n));
  DateTime get tomorrow => today.add(const Duration(days: 1));

  /// Net sales (subtotal - discount, ex VAT) per day, oldest first.
  List<DayPoint> dailySales(int days) {
    final out = <DayPoint>[];
    for (var i = days - 1; i >= 0; i--) {
      final d = daysAgo(i);
      final next = d.add(const Duration(days: 1));
      final v = s.sales
          .where((x) => !x.date.isBefore(d) && x.date.isBefore(next))
          .fold(0, (a, x) => a + x.net);
      out.add(DayPoint(d, v));
    }
    return out;
  }

  /// Units sold per product over the last [days] (base units).
  Map<String, double> unitsSold(int days) {
    final from = daysAgo(days - 1);
    final m = <String, double>{};
    for (final i in s.sales) {
      if (i.date.isBefore(from)) continue;
      for (final l in i.lines) {
        m[l.productId] = (m[l.productId] ?? 0) + l.baseQty;
      }
    }
    return m;
  }

  Map<String, int> revenueByProduct(int days) {
    final from = daysAgo(days - 1);
    final m = <String, int>{};
    for (final i in s.sales) {
      if (i.date.isBefore(from)) continue;
      for (final l in i.lines) {
        m[l.productId] = (m[l.productId] ?? 0) + l.total;
      }
    }
    return m;
  }

  Map<String, int> revenueByCategory(int days) {
    final r = revenueByProduct(days);
    final m = <String, int>{};
    r.forEach((pid, v) {
      final c = s.product(pid)?.category ?? '';
      m[c] = (m[c] ?? 0) + v;
    });
    return m;
  }

  Map<String, int> expensesByCategory(DateTime from, DateTime to) {
    final m = <String, int>{};
    for (final e in s.expenses) {
      if (e.date.isBefore(from) || !e.date.isBefore(to)) continue;
      m[e.category] = (m[e.category] ?? 0) + e.amount;
    }
    return m;
  }

  /// Days of stock left at the recent sales pace. null when nothing sells.
  double? daysLeft(Product p, {int window = 30}) {
    final sold = unitsSold(window)[p.id] ?? 0;
    if (sold <= 0) return null;
    return p.stock / (sold / window);
  }

  /// FIFO aging of what each customer still owes.
  List<AgingBucket> aging() {
    final out = <AgingBucket>[];
    for (final c in s.parties.where((p) => p.type == 'customer')) {
      final debits = <MapEntry<DateTime, int>>[];
      var credits = 0;
      final entries = [...s.journal]..sort((a, b) => a.date.compareTo(b.date));
      for (final e in entries) {
        for (final l in e.lines) {
          if (l.account != AccountCodes.receivables || l.partyId != c.id) continue;
          if (l.debit > 0) debits.add(MapEntry(e.date, l.debit));
          credits += l.credit;
        }
      }
      var d0 = 0, d31 = 0, d61 = 0, d90 = 0;
      for (final d in debits) {
        var amt = d.value;
        if (credits > 0) {
          final used = credits >= amt ? amt : credits;
          credits -= used;
          amt -= used;
        }
        if (amt <= 0) continue;
        final age = today.difference(startOfDay(d.key)).inDays;
        if (age <= 30) {
          d0 += amt;
        } else if (age <= 60) {
          d31 += amt;
        } else if (age <= 90) {
          d61 += amt;
        } else {
          d90 += amt;
        }
      }
      if (d0 + d31 + d61 + d90 > 0) out.add(AgingBucket(c.id, d0, d31, d61, d90));
    }
    out.sort((a, b) => b.total.compareTo(a.total));
    return out;
  }

  /// Average net sales by weekday over the last 8 weeks (Mon=1..Sun=7).
  Map<int, int> weekdayAverage() {
    final pts = dailySales(56);
    final sum = <int, int>{};
    final cnt = <int, int>{};
    for (final p in pts) {
      sum[p.day.weekday] = (sum[p.day.weekday] ?? 0) + p.value;
      cnt[p.day.weekday] = (cnt[p.day.weekday] ?? 0) + 1;
    }
    return {for (final k in sum.keys) k: (sum[k]! / cnt[k]!).round()};
  }

  /// Next [n] days. Same-weekday average, scaled by the recent trend.
  List<DayPoint> forecast(int n) {
    final avg = weekdayAverage();
    final last14 = dailySales(14).fold(0, (a, p) => a + p.value);
    final prev14 = dailySales(28).take(14).fold(0, (a, p) => a + p.value);
    var trend = prev14 > 0 ? last14 / prev14 : 1.0;
    trend = trend.clamp(0.8, 1.25);
    return [
      for (var i = 0; i < n; i++)
        DayPoint(
          tomorrow.add(Duration(days: i)),
          ((avg[tomorrow.add(Duration(days: i)).weekday] ?? 0) * trend).round(),
        )
    ];
  }

  double growth(int days) {
    final cur = dailySales(days).fold(0, (a, p) => a + p.value);
    final all = dailySales(days * 2);
    final prev = all.take(days).fold(0, (a, p) => a + p.value);
    if (prev == 0) return 0;
    return (cur - prev) / prev * 100;
  }

  List<Insight> insights() {
    final out = <Insight>[];

    // 1. Sales trend
    final g = growth(7);
    if (g.abs() >= 3) {
      out.add(Insight(
        g > 0 ? Severity.good : Severity.warn,
        g > 0
            ? t('المبيعات في ارتفاع', 'Sales are up')
            : t('المبيعات في انخفاض', 'Sales are down'),
        t('مبيعات آخر 7 أيام ${g > 0 ? 'أعلى' : 'أقل'} بنسبة ${pct(g.abs())} من الأسبوع السابق.',
            'Last 7 days are ${pct(g.abs())} ${g > 0 ? 'higher' : 'lower'} than the week before.'),
        route: 'reports',
      ));
    }

    // 2. Stock-out risk
    final risky = <Product>[];
    for (final p in s.products) {
      final dl = daysLeft(p);
      if ((dl != null && dl < 7) || (p.stock <= p.minStock && dl != null)) risky.add(p);
    }
    risky.sort((a, b) => (daysLeft(a) ?? 999).compareTo(daysLeft(b) ?? 999));
    if (risky.isNotEmpty) {
      final top = risky.take(3).map((p) => p.name).join(t('، ', ', '));
      out.add(Insight(
        Severity.warn,
        t('${num0(risky.length)} أصناف قد تنفد قريباً', '${num0(risky.length)} items may run out soon'),
        t('الأقرب: $top. اطلب قبل نفادها.', 'Closest: $top. Reorder before they run out.'),
        route: 'inventory',
      ));
    }

    // 3. Aging debts
    final ag = aging();
    final old = ag.fold(0, (a, b) => a + b.d61 + b.d90);
    if (old > 0) {
      final worst = ag.firstWhere((b) => b.d61 + b.d90 > 0);
      out.add(Insight(
        Severity.warn,
        t('ديون متأخرة أكثر من 60 يوماً', 'Debts older than 60 days'),
        t('${money(old, symbol: true)} على العملاء. أكبرها: ${s.party(worst.customerId)?.name ?? ''}.',
            '${money(old, symbol: true)} owed. Largest: ${s.party(worst.customerId)?.name ?? ''}.'),
        route: 'parties',
      ));
    }

    // 4. Expense spike (last 7 days vs weekly average of the 8 weeks before)
    final cur = expensesByCategory(daysAgo(6), tomorrow);
    final prev = expensesByCategory(daysAgo(62), daysAgo(6));
    for (final e in cur.entries) {
      final avg = (prev[e.key] ?? 0) / 8;
      if (e.value > 8000 && e.value > avg * 2.5) {
        out.add(Insight(
          Severity.warn,
          t('ارتفاع مصروف: ${e.key}', 'Expense spike: ${e.key}'),
          t('${money(e.value, symbol: true)} هذا الأسبوع مقابل متوسط ${money(avg.round(), symbol: true)} أسبوعياً.',
              '${money(e.value, symbol: true)} this week vs a weekly average of ${money(avg.round(), symbol: true)}.'),
          route: 'expenses',
        ));
        break;
      }
    }

    // 4b. Cash pressure
    final liquid = s.cashBalance + s.bankBalance;
    if (s.totalPayables > liquid && liquid >= 0) {
      out.add(Insight(
        Severity.warn,
        t('مستحقات الموردين أكبر من السيولة', 'Supplier dues exceed cash on hand'),
        t('السيولة ${money(liquid, symbol: true)} والمستحق للموردين ${money(s.totalPayables, symbol: true)}.',
            'Liquid funds ${money(liquid, symbol: true)}, owed to suppliers ${money(s.totalPayables, symbol: true)}.'),
        route: 'parties',
      ));
    }

    // 5. Low-margin products that actually sell
    final sold = unitsSold(30);
    final thin = s.products.where((p) {
      if ((sold[p.id] ?? 0) < 10 || p.price <= 0) return false;
      return (p.price - p.cost) / p.price < 0.2;
    }).toList();
    if (thin.isNotEmpty) {
      thin.sort((a, b) => ((a.price - a.cost) / a.price).compareTo((b.price - b.cost) / b.price));
      final p = thin.first;
      out.add(Insight(
        Severity.info,
        t('هامش ربح ضعيف: ${p.name}', 'Thin margin: ${p.name}'),
        t('الهامش ${pct((p.price - p.cost) / p.price * 100)} فقط وهو يُباع باستمرار. راجع السعر.',
            'Margin is only ${pct((p.price - p.cost) / p.price * 100)} and it sells steadily. Review the price.'),
        route: 'inventory',
      ));
    }

    // 6. Slow movers with money tied up
    final slow = s.products.where((p) => p.stock > 0 && (sold[p.id] ?? 0) == 0).toList();
    if (slow.isNotEmpty) {
      final tied = slow.fold(0, (a, p) => a + (p.stock * p.cost).round());
      out.add(Insight(
        Severity.info,
        t('${num0(slow.length)} أصناف لم تُبَع منذ 30 يوماً', '${num0(slow.length)} items unsold for 30 days'),
        t('قيمتها ${money(tied, symbol: true)} من المخزون. فكر بعرض خاص.',
            'About ${money(tied, symbol: true)} tied up in stock. Consider a promotion.'),
        route: 'inventory',
      ));
    }

    // 7. Best weekday
    final wd = weekdayAverage();
    if (wd.isNotEmpty) {
      final best = wd.entries.reduce((a, b) => a.value >= b.value ? a : b);
      out.add(Insight(
        Severity.good,
        t('أفضل يوم مبيعاً: ${weekdayName(best.key)}', 'Best day: ${weekdayName(best.key)}'),
        t('متوسط ${money(best.value, symbol: true)} في اليوم. جهّز المخزون والموظفين له.',
            'Averages ${money(best.value, symbol: true)} a day. Staff and stock up for it.'),
        route: 'reports',
      ));
    }

    // 8. Top seller
    final rev = revenueByProduct(30);
    if (rev.isNotEmpty) {
      final top = rev.entries.reduce((a, b) => a.value >= b.value ? a : b);
      final p = s.product(top.key);
      if (p != null) {
        out.add(Insight(
          Severity.good,
          t('الأكثر مبيعاً: ${p.name}', 'Top seller: ${p.name}'),
          t('${money(top.value, symbol: true)} خلال 30 يوماً.',
              '${money(top.value, symbol: true)} in the last 30 days.'),
          route: 'reports',
        ));
      }
    }
    return out;
  }
}
