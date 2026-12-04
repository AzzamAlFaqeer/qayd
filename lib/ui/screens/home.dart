import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/insights.dart';
import '../shell.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sales.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final a = Analytics(s);
    final today = a.today;
    final tomorrow = a.tomorrow;
    final todaySales = s.salesBetween(today, tomorrow);
    final todayNet = todaySales.fold(0, (x, i) => x + i.net);
    final todayProfit = todaySales.fold(0, (x, i) => x + i.profit);
    final week = a.dailySales(7);
    final weekTotal = week.fold(0, (x, p) => x + p.value);
    final low = s.products.where((p) => p.lowStock).toList()
      ..sort((x, y) => (x.stock / (x.minStock == 0 ? 1 : x.minStock)).compareTo(y.stock / (y.minStock == 0 ? 1 : y.minStock)));
    final recent = ([...s.sales]..sort((x, y) => y.date.compareTo(x.date))).take(5).toList();
    final insights = a.insights().take(3).toList();
    final cs = Theme.of(context).colorScheme;
    final wide = isWide(context);

    final hero = Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Palette.tealDark, Palette.teal], begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(t('مبيعات اليوم', "Today's sales"), style: const TextStyle(color: Colors.white70, fontSize: 14)),
          const Spacer(),
          const Icon(Icons.trending_up, color: Colors.white70),
        ]),
        const SizedBox(height: 6),
        Text(money(todayNet, symbol: true),
            style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Row(children: [
          _heroStat(t('فواتير', 'Invoices'), num0(todaySales.length)),
          const SizedBox(width: 24),
          _heroStat(t('ربح', 'Profit'), money(todayProfit)),
          const SizedBox(width: 24),
          _heroStat(t('7 أيام', '7 days'), money(weekTotal)),
        ]),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Palette.terracotta, foregroundColor: Colors.white),
            onPressed: () => openSection(context, 'cashier'),
            icon: const Icon(Icons.point_of_sale),
            label: Text(t('فتح الكاشير', 'Open cashier')),
          ),
        ),
      ]),
    );

    final kpis = TileGrid(minWidth: wide ? 190 : 150, children: [
      StatTile(icon: Icons.inventory_2_outlined, label: t('قيمة المخزون (تكلفة)', 'Stock value (cost)'),
          value: money(s.inventoryValue), sub: t('بيع ${compact(s.inventorySellValue)}', 'sell ${compact(s.inventorySellValue)}'),
          onTap: () => openSection(context, 'inventory')),
      StatTile(icon: Icons.account_balance_wallet_outlined, label: t('السيولة (صندوق وبنك)', 'Cash and bank'),
          value: money(s.cashBalance + s.bankBalance), color: Palette.good, onTap: () => openSection(context, 'treasury')),
      StatTile(icon: Icons.person_outline, label: t('ديون العملاء', 'Customer debts'),
          value: money(s.totalReceivables), color: Palette.warn, onTap: () => openSection(context, 'parties')),
      StatTile(icon: Icons.local_shipping_outlined, label: t('مستحق للموردين', 'Owed to suppliers'),
          value: money(s.totalPayables), color: Palette.bad, onTap: () => openSection(context, 'parties')),
    ]);

    final chart = Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(t('مبيعات الأسبوع', 'Sales this week'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const Spacer(),
          Pill(money(weekTotal, symbol: true), color: cs.primary),
        ]),
        Text(t('آخر 7 أيام', 'Last 7 days'), style: TextStyle(fontSize: 12, color: mutedOf(context))),
        const SizedBox(height: 14),
        BarChart(points: week),
      ]),
    );

    final insightCards = Column(children: [
      for (final i in insights)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: InsightCard(i),
        ),
    ]);

    final lowCard = Panel(
      padding: EdgeInsets.zero,
      child: Column(children: [
        ListTile(
          leading: const Icon(Icons.warning_amber_rounded, color: Palette.warn),
          title: Text(t('أصناف على وشك النفاد', 'Running low'), style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: TextButton(onPressed: () => openSection(context, 'inventory'), child: Text(t('الكل', 'All'))),
        ),
        if (low.isEmpty)
          Padding(padding: const EdgeInsets.all(16), child: Text(t('كل الأصناف بمستويات جيدة', 'Everything is well stocked')))
        else
          for (final p in low.take(5))
            ListTile(
              dense: true,
              title: Text(p.name),
              trailing: Pill('${qty(p.stock)} ${p.baseUnit}', color: p.stock <= 0 ? Palette.bad : Palette.warn),
            ),
      ]),
    );

    final recentCard = Panel(
      padding: EdgeInsets.zero,
      child: Column(children: [
        ListTile(
          leading: const Icon(Icons.receipt_long_outlined),
          title: Text(t('آخر الفواتير', 'Latest invoices'), style: const TextStyle(fontWeight: FontWeight.w700)),
          trailing: TextButton(onPressed: () => openSection(context, 'sales'), child: Text(t('السجل', 'History'))),
        ),
        for (final i in recent)
          ListTile(
            dense: true,
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: i.id))),
            title: Text(i.partyName.isEmpty ? t('عميل نقدي', 'Walk-in customer') : i.partyName),
            subtitle: Text('${i.number}  ·  ${fmtTime(i.date)}'),
            trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(money(i.total), style: const TextStyle(fontWeight: FontWeight.w700)),
              Pill(i.paid >= i.total ? t('مدفوعة', 'Paid') : t('آجلة', 'On credit'),
                  color: i.paid >= i.total ? Palette.good : Palette.warn),
            ]),
          ),
      ]),
    );

    final quick = TileGrid(minWidth: 140, gap: 10, children: [
      _quick(context, Icons.person_add_alt, t('عميل جديد', 'New customer'), 'parties'),
      _quick(context, Icons.local_shipping_outlined, t('فاتورة شراء', 'Purchase'), 'purchases'),
      _quick(context, Icons.receipt, t('سند جديد', 'New voucher'), 'treasury'),
      _quick(context, Icons.bar_chart, t('التقارير', 'Reports'), 'reports'),
    ]);

    return PageShell(
      title: t('مساء الخير', 'Good evening'),
      subtitle: '${s.settings.shopName}  ·  ${fmtLongDate(today)}',
      actions: [
        IconButton(
          tooltip: t('الإعدادات', 'Settings'),
          onPressed: () => openSection(context, 'settings'),
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(flex: 5, child: hero),
            const SizedBox(width: 16),
            Expanded(flex: 6, child: kpis),
          ])
        else ...[hero, const SizedBox(height: 14), kpis],
        const SizedBox(height: 14),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: chart),
            const SizedBox(width: 16),
            Expanded(child: insightCards),
          ])
        else ...[chart, SectionTitle(t('رؤى سريعة', 'Quick insights'), trailing: TextButton(onPressed: () => openSection(context, 'insights'), child: Text(t('المزيد', 'More')))), insightCards],
        const SizedBox(height: 14),
        if (wide)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: lowCard),
            const SizedBox(width: 16),
            Expanded(child: recentCard),
          ])
        else ...[lowCard, const SizedBox(height: 14), recentCard],
        SectionTitle(t('إجراءات سريعة', 'Quick actions')),
        quick,
      ]),
    );
  }

  Widget _heroStat(String l, String v) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l, style: const TextStyle(color: Colors.white60, fontSize: 12)),
        Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
      ]);

  Widget _quick(BuildContext c, IconData i, String l, String route) => Panel(
        onTap: () => openSection(c, route),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
        child: Row(children: [
          Icon(i, color: Theme.of(c).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(l, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}

class InsightCard extends StatelessWidget {
  const InsightCard(this.i, {super.key});
  final Insight i;
  @override
  Widget build(BuildContext context) {
    final color = switch (i.severity) {
      Severity.good => Palette.good,
      Severity.warn => Palette.warn,
      Severity.info => Theme.of(context).colorScheme.primary,
    };
    final icon = switch (i.severity) {
      Severity.good => Icons.trending_up,
      Severity.warn => Icons.priority_high,
      Severity.info => Icons.lightbulb_outline,
    };
    return Panel(
      onTap: i.route == null ? null : () => openSection(context, i.route!),
      padding: const EdgeInsets.all(14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(i.title, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(i.body, style: TextStyle(fontSize: 13, color: mutedOf(context))),
          ]),
        ),
      ]),
    );
  }
}
