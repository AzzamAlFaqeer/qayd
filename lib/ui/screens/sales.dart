import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../theme.dart';
import '../widgets.dart';
import '../../core/export.dart';

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  int tab = 0;
  String range = '7';
  String paidFilter = 'all';
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final today = startOfDay(s.now());
    final from = range == 'today'
        ? today
        : range == '7'
            ? today.subtract(const Duration(days: 6))
            : range == 'month'
                ? DateTime(today.year, today.month, 1)
                : DateTime(2000);
    final q = search.text.trim();
    final list = s.sales.where((i) {
      if (i.date.isBefore(from)) return false;
      if (paidFilter == 'paid' && i.paid < i.total) return false;
      if (paidFilter == 'due' && i.paid >= i.total) return false;
      if (q.isEmpty) return true;
      return i.number.toLowerCase().contains(q.toLowerCase()) || i.partyName.contains(q);
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final total = list.fold(0, (a, i) => a + i.total);
    final collected = list.fold(0, (a, i) => a + i.paid);
    final rets = s.returns.where((r) => !r.date.isBefore(from)).toList()..sort((a, b) => b.date.compareTo(a.date));

    Widget chip(String id, String label) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: ChoiceChip(label: Text(label), selected: range == id, onSelected: (_) => setState(() => range = id)),
        );

    return PageShell(
      title: t('المبيعات', 'Sales'),
      subtitle: t('${num0(list.length)} فاتورة — ${money(total, symbol: true)}', '${num0(list.length)} invoices — ${money(total, symbol: true)}'),
      actions: [
        IconButton(
          tooltip: t('تصدير CSV', 'Export CSV'),
          onPressed: () => exportText(context, 'sales.csv', salesCsv(list)),
          icon: const Icon(Icons.file_download_outlined),
        ),
      ],
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 0, label: Text(t('الفواتير', 'Invoices')), icon: const Icon(Icons.receipt_long, size: 18)),
            ButtonSegment(value: 1, label: Text(t('المرتجعات (${num0(rets.length)})', 'Returns (${num0(rets.length)})')), icon: const Icon(Icons.undo, size: 18)),
          ],
          selected: {tab},
          onSelectionChanged: (v) => setState(() => tab = v.first),
        ),
        const SizedBox(height: 12),
        TileGrid(minWidth: 150, children: [
          StatTile(icon: Icons.summarize_outlined, label: t('إجمالي المبيعات', 'Total sales'), value: money(total)),
          StatTile(icon: Icons.download_done, label: t('المحصّل', 'Collected'), value: money(collected), color: Palette.good),
          StatTile(icon: Icons.hourglass_bottom, label: t('المتبقي', 'Outstanding'), value: money(total - collected), color: Palette.bad),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: t('ابحث برقم الفاتورة أو العميل', 'Search invoice number or customer'), prefixIcon: const Icon(Icons.search)),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            chip('today', t('اليوم', 'Today')),
            chip('7', t('7 أيام', '7 days')),
            chip('month', t('هذا الشهر', 'This month')),
            chip('all', t('الكل', 'All')),
            Container(width: 1, height: 24, color: Theme.of(context).dividerColor, margin: const EdgeInsets.symmetric(horizontal: 8)),
            for (final e in {'all': t('الكل', 'All'), 'paid': t('مدفوعة', 'Paid'), 'due': t('غير مسددة', 'Unpaid')}.entries)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(label: Text(e.value), selected: paidFilter == e.key, onSelected: (_) => setState(() => paidFilter = e.key)),
              ),
          ]),
        ),
        const SizedBox(height: 12),
        if (tab == 0)
          Panel(
            padding: EdgeInsets.zero,
            child: list.isEmpty
                ? EmptyState(icon: Icons.receipt_long_outlined, title: t('لا توجد فواتير', 'No invoices'))
                : Column(children: [
                    for (final i in list.take(150)) ...[
                      ListTile(
                        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: i.id))),
                        leading: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                          child: Icon(i.method == 'card' ? Icons.credit_card : (i.method == 'credit' ? Icons.schedule : Icons.payments_outlined), size: 20, color: Theme.of(context).colorScheme.primary),
                        ),
                        title: Text(i.partyName.isEmpty ? t('عميل نقدي', 'Walk-in customer') : i.partyName, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${i.number}  ·  ${fmtDate(i.date)}  ${fmtTime(i.date)}'),
                        trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Text(money(i.total), style: const TextStyle(fontWeight: FontWeight.w700)),
                          Pill(i.paid >= i.total ? t('مدفوعة', 'Paid') : (i.paid > 0 ? t('جزئية', 'Partial') : t('آجلة', 'Credit')),
                              color: i.paid >= i.total ? Palette.good : Palette.warn),
                        ]),
                      ),
                      const Divider(),
                    ],
                    if (list.length > 150)
                      Padding(padding: const EdgeInsets.all(12), child: Text(t('يعرض أحدث 150 فاتورة. ضيّق البحث لرؤية المزيد.', 'Showing the latest 150. Narrow the search to see more.'), style: TextStyle(color: mutedOf(context)))),
                  ]),
          )
        else
          Panel(
            padding: EdgeInsets.zero,
            child: rets.isEmpty
                ? EmptyState(icon: Icons.undo, title: t('لا توجد مرتجعات', 'No returns'))
                : Column(children: [
                    for (final r in rets) ...[
                      ListTile(
                        title: Text('${r.number}  ·  ${s.invoice(r.invoiceId)?.number ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${fmtDate(r.date)}  ·  ${r.lines.map((l) => '${l.name} ×${qty(l.qty)}').join('، ')}'),
                        trailing: Text('-${money(s.returnTotal(r))}', style: const TextStyle(fontWeight: FontWeight.w700, color: Palette.bad)),
                      ),
                      const Divider(),
                    ],
                  ]),
          ),
      ]),
    );
  }
}

class InvoiceDetailScreen extends StatelessWidget {
  const InvoiceDetailScreen({super.key, required this.invoiceId});
  final String invoiceId;

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final inv = s.invoice(invoiceId);
    if (inv == null) return PageShell(title: '', child: const SizedBox());
    final isSale = inv.kind == 'sale';
    final due = inv.total - inv.paid;
    final returned = s.returns.where((r) => r.invoiceId == inv.id).toList();
    final canReturn = isSale && inv.lines.any((l) => l.qty - s.returnedQty(inv.id, l.productId) > 1e-9);
    return PageShell(
      title: inv.number,
      subtitle: '${fmtDate(inv.date)}  ${fmtTime(inv.date)}',
      maxWidth: 760,
      actions: [
        IconButton(
          tooltip: t('مشاركة PDF', 'Share PDF'),
          onPressed: () => shareInvoicePdf(context, s, inv),
          icon: const Icon(Icons.picture_as_pdf_outlined),
        ),
      ],
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Panel(
          child: Column(children: [
            _kv(context, isSale ? t('العميل', 'Customer') : t('المورد', 'Supplier'), inv.partyName.isEmpty ? t('عميل نقدي', 'Walk-in customer') : inv.partyName),
            _kv(context, t('طريقة الدفع', 'Payment'), methodLabel(inv.method)),
          ]),
        ),
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final l in inv.lines) ...[
              ListTile(
                title: Text(l.name),
                subtitle: Text('${qty(l.qty)} ${l.unit} × ${money(l.unitPrice)}'),
                trailing: Text(money(l.total), style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              const Divider(),
            ],
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(children: [
                _kv(context, t('المجموع', 'Subtotal'), money(inv.subtotal)),
                if (inv.discount > 0) _kv(context, t('الخصم', 'Discount'), '-${money(inv.discount)}'),
                if (inv.taxRate > 0) _kv(context, t('ضريبة ${pct(inv.taxRate)}', 'VAT ${pct(inv.taxRate)}'), money(inv.tax)),
                const SizedBox(height: 4),
                Row(children: [
                  Text(t('الإجمالي', 'Total'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
                  const Spacer(),
                  Text(money(inv.total, symbol: true), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
                ]),
                const SizedBox(height: 6),
                _kv(context, t('المدفوع عند الإنشاء', 'Paid at creation'), money(inv.paid)),
                if (due > 0) _kv(context, t('المتبقي عند الإنشاء', 'Remaining at creation'), money(due), color: Palette.bad),
                if (isSale) _kv(context, t('الربح', 'Profit'), money(inv.profit), color: Palette.good),
              ]),
            ),
          ]),
        ),
        if (returned.isNotEmpty) ...[
          SectionTitle(t('المرتجعات', 'Returns')),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final r in returned)
                ListTile(title: Text(r.number), subtitle: Text(fmtDate(r.date)), trailing: Text('-${money(s.returnTotal(r))}', style: const TextStyle(color: Palette.bad, fontWeight: FontWeight.w700))),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        if (canReturn)
          OutlinedButton.icon(
            onPressed: () => _returnDialog(context, s, inv),
            icon: const Icon(Icons.undo),
            label: Text(t('إنشاء مرتجع', 'Create return')),
          ),
      ]),
    );
  }

  Widget _kv(BuildContext c, String k, String v, {Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(k, style: TextStyle(color: mutedOf(c))),
          const Spacer(),
          Text(v, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
        ]),
      );

  Future<void> _returnDialog(BuildContext context, store, Invoice inv) async {
    final q = <String, double>{};
    String refund = inv.partyId != null && inv.paid < inv.total ? 'credit' : 'cash';
    await showDialog<void>(
      context: context,
      builder: (dc) => StatefulBuilder(builder: (dc, set) {
        return AlertDialog(
          title: Text(t('مرتجع ${inv.number}', 'Return for ${inv.number}')),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final l in inv.lines)
                Builder(builder: (_) {
                  final left = l.qty - store.returnedQty(inv.id, l.productId);
                  if (left <= 1e-9) return const SizedBox();
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l.name),
                    subtitle: Text(t('المتاح للإرجاع ${qty(left)}', 'Returnable ${qty(left)}')),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      IconButton(onPressed: () => set(() => q[l.productId] = ((q[l.productId] ?? 0) - 1).clamp(0, left).toDouble()), icon: const Icon(Icons.remove_circle_outline)),
                      Text(qty(q[l.productId] ?? 0)),
                      IconButton(onPressed: () => set(() => q[l.productId] = ((q[l.productId] ?? 0) + 1).clamp(0, left).toDouble()), icon: const Icon(Icons.add_circle_outline)),
                    ]),
                  );
                }),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: 'cash', label: Text(t('استرداد نقدي', 'Cash refund'))),
                  if (inv.partyId != null) ButtonSegment(value: 'credit', label: Text(t('خصم من الرصيد', 'Credit balance'))),
                ],
                selected: {refund},
                onSelectionChanged: (v) => set(() => refund = v.first),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dc), child: Text(t('إلغاء', 'Cancel'))),
            FilledButton(
              onPressed: q.values.every((v) => v <= 0)
                  ? null
                  : () {
                      try {
                        store.addReturn(invoiceId: inv.id, qtyByProduct: q, refund: refund);
                        Navigator.pop(dc);
                      } catch (e) {
                        toast(context, '$e', error: true);
                      }
                    },
              child: Text(t('تأكيد المرتجع', 'Confirm return')),
            ),
          ],
        );
      }),
    );
  }
}
