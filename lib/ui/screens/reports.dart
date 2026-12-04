import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/insights.dart';
import '../../core/models.dart';
import '../theme.dart';
import '../widgets.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String period = 'month';
  int tab = 0;

  (DateTime, DateTime, DateTime, DateTime) range(DateTime today) {
    final tomorrow = today.add(const Duration(days: 1));
    switch (period) {
      case 'today':
        return (today, tomorrow, today.subtract(const Duration(days: 1)), today);
      case 'week':
        final f = today.subtract(const Duration(days: 6));
        return (f, tomorrow, f.subtract(const Duration(days: 7)), f);
      case 'year':
        final f = DateTime(today.year, 1, 1);
        return (f, tomorrow, DateTime(today.year - 1, 1, 1), DateTime(today.year - 1, today.month, today.day + 1));
      default:
        final f = DateTime(today.year, today.month, 1);
        final pf = DateTime(today.year, today.month - 1, 1);
        final len = tomorrow.difference(f).inDays;
        return (f, tomorrow, pf, pf.add(Duration(days: len)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final a = Analytics(s);
    final (from, to, pFrom, pTo) = range(a.today);
    int rev(DateTime f, DateTime t2) => s.revenue(from: f, to: t2);
    final cur = (rev: rev(from, to), cogs: s.costOfGoods(from: from, to: to), opex: s.operatingExpenses(from: from, to: to));
    final prev = (rev: rev(pFrom, pTo), cogs: s.costOfGoods(from: pFrom, to: pTo), opex: s.operatingExpenses(from: pFrom, to: pTo));
    final gp = cur.rev - cur.cogs;
    final np = gp - cur.opex;
    final pgp = prev.rev - prev.cogs;
    final pnp = pgp - prev.opex;
    final days = to.difference(from).inDays.clamp(1, 400);
    final series = a.dailySales(days > 31 ? 31 : days);
    final cat = a.revenueByCategory(days);
    final catItems = (cat.entries.toList()..sort((x, y) => y.value.compareTo(x.value)));
    final rank = a.revenueByProduct(days).entries.toList()..sort((x, y) => y.value.compareTo(x.value));

    Widget delta(int c, int p) {
      if (p == 0) return const SizedBox();
      final d = (c - p) / p.abs() * 100;
      return Pill('${d >= 0 ? '+' : '-'} ${pct(d.abs())}', color: d >= 0 ? Palette.good : Palette.bad);
    }

    Widget row(String l, int v, {int? p, bool bold = false, Color? color}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(child: Text(l, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
            if (p != null) delta(v, p),
            const SizedBox(width: 10),
            Text(money(v), style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 17 : 15, color: color)),
          ]),
        );

    final pnl = Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('قائمة الدخل', 'Income statement'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        const SizedBox(height: 6),
        row(t('صافي المبيعات', 'Net sales'), cur.rev, p: prev.rev),
        row(t('تكلفة البضاعة المباعة', 'Cost of goods sold'), -cur.cogs, p: -prev.cogs),
        const Divider(),
        row(t('مجمل الربح', 'Gross profit'), gp, p: pgp, bold: true),
        row(t('المصروفات والرواتب', 'Expenses and salaries'), -cur.opex, p: -prev.opex),
        const Divider(),
        row(t('صافي الربح', 'Net profit'), np, p: pnp, bold: true, color: np >= 0 ? Palette.good : Palette.bad),
        const SizedBox(height: 6),
        Text(t('هامش الربح الإجمالي ${cur.rev == 0 ? '—' : pct(gp / cur.rev * 100)}  ·  الصافي ${cur.rev == 0 ? '—' : pct(np / cur.rev * 100)}',
            'Gross margin ${cur.rev == 0 ? '—' : pct(gp / cur.rev * 100)}  ·  Net ${cur.rev == 0 ? '—' : pct(np / cur.rev * 100)}'), style: TextStyle(fontSize: 12, color: mutedOf(context))),
      ]),
    );

    final bs = _balanceSheet(context, s);

    return PageShell(
      title: t('التقارير', 'Reports'),
      subtitle: t('تقارير مالية وتشغيلية', 'Financial and operating reports'),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 0, label: Text(t('الأداء', 'Performance'))),
            ButtonSegment(value: 1, label: Text(t('المنتجات', 'Products'))),
            ButtonSegment(value: 2, label: Text(t('الميزانية', 'Balance sheet'))),
          ],
          selected: {tab},
          onSelectionChanged: (v) => setState(() => tab = v.first),
        ),
        const SizedBox(height: 12),
        if (tab != 2)
          Wrap(spacing: 8, children: [
            for (final e in {'today': t('اليوم', 'Today'), 'week': t('الأسبوع', 'Week'), 'month': t('الشهر', 'Month'), 'year': t('السنة', 'Year')}.entries)
              ChoiceChip(label: Text(e.value), selected: period == e.key, onSelected: (_) => setState(() => period = e.key)),
          ]),
        const SizedBox(height: 12),
        if (tab == 0) ...[
          TileGrid(minWidth: 150, children: [
            StatTile(icon: Icons.trending_up, label: t('الإيرادات', 'Revenue'), value: money(cur.rev), sub: prev.rev == 0 ? null : pct((cur.rev - prev.rev) / prev.rev * 100)),
            StatTile(icon: Icons.account_balance, label: t('مجمل الربح', 'Gross profit'), value: money(gp), color: Palette.good),
            StatTile(icon: Icons.payments_outlined, label: t('المصروفات', 'Expenses'), value: money(cur.opex), color: Palette.bad),
            StatTile(icon: Icons.savings_outlined, label: t('صافي الربح', 'Net profit'), value: money(np), color: np >= 0 ? Palette.good : Palette.bad),
          ]),
          const SizedBox(height: 12),
          pnl,
          const SizedBox(height: 12),
          Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('المبيعات اليومية', 'Daily sales'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 14),
            BarChart(points: series, height: 160, labelEvery: series.length > 14 ? 3 : 1),
          ])),
          const SizedBox(height: 12),
          _comparison(context, s, a),
        ],
        if (tab == 1) ...[
          Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('المبيعات حسب التصنيف', 'Sales by category'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            catItems.isEmpty ? const SizedBox() : ShareBars(items: catItems),
          ])),
          const SizedBox(height: 12),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              ListTile(title: Text(t('الأكثر مبيعاً', 'Top sellers'), style: const TextStyle(fontWeight: FontWeight.w800))),
              const Divider(),
              for (final e in rank.take(10)) ...[
                ListTile(
                  dense: true,
                  title: Text(s.product(e.key)?.name ?? ''),
                  subtitle: Text(t('${qty(a.unitsSold(days)[e.key] ?? 0)} وحدة', '${qty(a.unitsSold(days)[e.key] ?? 0)} units')),
                  trailing: Text(money(e.value), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                const Divider(),
              ],
            ]),
          ),
        ],
        if (tab == 2) bs,
      ]),
    );
  }

  Widget _comparison(BuildContext context, s, Analytics a) {
    final today = a.today;
    final tomorrow = a.tomorrow;
    final wk = today.subtract(const Duration(days: 6));
    final mo = DateTime(today.year, today.month, 1);
    Widget col(String l, DateTime f) {
      final r = s.revenue(from: f, to: tomorrow) as int;
      final c = s.costOfGoods(from: f, to: tomorrow) as int;
      final o = s.operatingExpenses(from: f, to: tomorrow) as int;
      return Expanded(
        child: Column(children: [
          Text(l, style: TextStyle(color: mutedOf(context), fontSize: 12)),
          const SizedBox(height: 6),
          Text(money(r), style: const TextStyle(color: Palette.good, fontWeight: FontWeight.w700)),
          Text(money(c + o), style: const TextStyle(color: Palette.bad)),
          const Divider(),
          Text(money(r - c - o), style: const TextStyle(fontWeight: FontWeight.w800)),
        ]),
      );
    }

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('مقارنة الفترات', 'Period comparison'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        Text(t('أخضر: إيراد · أحمر: تكلفة ومصروفات · أسود: صافي', 'Green: revenue · red: costs and expenses · bold: net'), style: TextStyle(fontSize: 11, color: mutedOf(context))),
        const SizedBox(height: 10),
        Row(children: [col(t('اليوم', 'Today'), today), col(t('الأسبوع', 'Week'), wk), col(t('الشهر', 'Month'), mo)]),
      ]),
    );
  }

  Widget _balanceSheet(BuildContext context, s) {
    int b(String c) => s.balance(c) as int;
    final cash = b(AccountCodes.cash) + b(AccountCodes.bank);
    final assets = cash + b(AccountCodes.receivables) + b(AccountCodes.inventory) + b(AccountCodes.vatInput);
    final liab = b(AccountCodes.payables) + b(AccountCodes.vatOutput) + b(AccountCodes.accruedSalaries);
    final equity = b(AccountCodes.capital) + b(AccountCodes.retained);
    final profit = s.netProfit() as int;
    Widget r(String l, int v, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [Expanded(child: Text(l, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500))), Text(money(v), style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600))]),
        );
    return Column(children: [
      Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('الأصول', 'Assets'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        r(t('النقد والبنك', 'Cash and bank'), cash),
        r(t('ذمم العملاء', 'Receivables'), b(AccountCodes.receivables)),
        r(t('المخزون', 'Inventory'), b(AccountCodes.inventory)),
        r(t('ضريبة المدخلات', 'Input VAT'), b(AccountCodes.vatInput)),
        const Divider(),
        r(t('إجمالي الأصول', 'Total assets'), assets, bold: true),
      ])),
      const SizedBox(height: 12),
      Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('الخصوم وحقوق الملكية', 'Liabilities and equity'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
        r(t('ذمم الموردين', 'Payables'), b(AccountCodes.payables)),
        r(t('ضريبة المخرجات', 'Output VAT'), b(AccountCodes.vatOutput)),
        r(t('رواتب مستحقة', 'Accrued salaries'), b(AccountCodes.accruedSalaries)),
        r(t('رأس المال', 'Capital'), equity),
        r(t('أرباح الفترة', 'Profit to date'), profit),
        const Divider(),
        r(t('إجمالي الخصوم وحقوق الملكية', 'Total liabilities and equity'), liab + equity + profit, bold: true),
      ])),
      const SizedBox(height: 8),
      Row(children: [
        Icon(assets == liab + equity + profit ? Icons.verified : Icons.error_outline, color: assets == liab + equity + profit ? Palette.good : Palette.bad, size: 18),
        const SizedBox(width: 6),
        Text(assets == liab + equity + profit ? t('الميزانية متوازنة', 'The balance sheet balances') : t('الميزانية غير متوازنة', 'Does not balance')),
      ]),
    ]);
  }
}
