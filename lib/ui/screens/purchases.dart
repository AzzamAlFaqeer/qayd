import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sales.dart' show InvoiceDetailScreen;

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});
  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  String filter = 'all';
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final q = search.text.trim();
    final list = s.purchases.where((i) {
      if (filter == 'paid' && i.paid < i.total) return false;
      if (filter == 'due' && i.paid >= i.total) return false;
      return q.isEmpty || i.number.toLowerCase().contains(q.toLowerCase()) || i.partyName.contains(q);
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final total = s.purchases.fold(0, (a, i) => a + i.total);
    return PageShell(
      title: t('المشتريات', 'Purchases'),
      subtitle: t('${num0(s.purchases.length)} فاتورة — ${money(total, symbol: true)}', '${num0(s.purchases.length)} invoices — ${money(total, symbol: true)}'),
      fab: FloatingActionButton.extended(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NewPurchaseScreen())),
        icon: const Icon(Icons.add),
        label: Text(t('فاتورة شراء', 'Purchase')),
      ),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: [
        TileGrid(minWidth: 150, children: [
          StatTile(icon: Icons.shopping_cart_outlined, label: t('إجمالي المشتريات', 'Total purchases'), value: money(total)),
          StatTile(icon: Icons.local_shipping_outlined, label: t('مستحق للموردين', 'Owed to suppliers'), value: money(s.totalPayables), color: Palette.bad),
        ]),
        const SizedBox(height: 12),
        TextField(controller: search, onChanged: (_) => setState(() {}), decoration: InputDecoration(hintText: t('ابحث برقم الفاتورة أو المورد', 'Search number or supplier'), prefixIcon: const Icon(Icons.search))),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [
          for (final e in {'all': t('الكل', 'All'), 'paid': t('مدفوعة', 'Paid'), 'due': t('غير مسددة', 'Unpaid')}.entries)
            ChoiceChip(label: Text(e.value), selected: filter == e.key, onSelected: (_) => setState(() => filter = e.key)),
        ]),
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: list.isEmpty
              ? EmptyState(icon: Icons.local_shipping_outlined, title: t('لا توجد مشتريات', 'No purchases'))
              : Column(children: [
                  for (final i in list) ...[
                    ListTile(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: i.id))),
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                        child: Icon(Icons.local_shipping_outlined, size: 20, color: Theme.of(context).colorScheme.primary),
                      ),
                      title: Text(i.partyName, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${i.number}  ·  ${fmtDate(i.date)}  ·  ${t('${num0(i.lines.length)} صنف', '${num0(i.lines.length)} items')}'),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(money(i.total), style: const TextStyle(fontWeight: FontWeight.w700)),
                        Pill(i.paid >= i.total ? t('مدفوعة', 'Paid') : (i.paid > 0 ? t('جزئية', 'Partial') : t('غير مدفوعة', 'Unpaid')),
                            color: i.paid >= i.total ? Palette.good : Palette.bad),
                      ]),
                    ),
                    const Divider(),
                  ],
                ]),
        ),
      ]),
    );
  }
}

class _PLine {
  _PLine(this.product, this.qty, this.price);
  Product product;
  double qty;
  int price; // per chosen unit
  int unitIndex = 0;
  String get unit => unitIndex == 0 ? product.baseUnit : product.extraUnits[unitIndex - 1].name;
  double get factor => unitIndex == 0 ? 1 : product.extraUnits[unitIndex - 1].factor;
}

class NewPurchaseScreen extends StatefulWidget {
  const NewPurchaseScreen({super.key, this.initialSupplierId, this.initialLines, this.initialNote});
  final String? initialSupplierId;
  final List<InvoiceLine>? initialLines;
  final String? initialNote;
  @override
  State<NewPurchaseScreen> createState() => _NewPurchaseScreenState();
}

class _NewPurchaseScreenState extends State<NewPurchaseScreen> {
  String? supplierId;
  final lines = <_PLine>[];
  String method = 'credit';
  final paidCtl = TextEditingController();
  final discountCtl = TextEditingController();
  DateTime date = DateTime.now();

  @override
  void initState() {
    super.initState();
    supplierId = widget.initialSupplierId;
  }

  bool _seeded = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_seeded) return;
    _seeded = true;
    final s = storeOf(context);
    for (final l in widget.initialLines ?? const <InvoiceLine>[]) {
      final p = s.product(l.productId);
      if (p != null) lines.add(_PLine(p, l.qty, l.unitPrice));
    }
  }

  @override
  void dispose() {
    paidCtl.dispose();
    discountCtl.dispose();
    super.dispose();
  }

  int get sub => lines.fold(0, (a, l) => a + (l.qty * l.price).round());

  Future<void> addLine() async {
    final s = storeOf(context);
    final p = await showModalBottomSheet<Product>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (c) => SizedBox(
        height: MediaQuery.sizeOf(c).height * 0.7,
        child: ListView(children: [
          for (final p in s.products)
            ListTile(
              title: Text(p.name),
              subtitle: Text('${t('المخزون', 'Stock')} ${qty(p.stock)} · ${t('تكلفة', 'cost')} ${money(p.cost)}'),
              onTap: () => Navigator.pop(c, p),
            ),
        ]),
      ),
    );
    if (p != null) setState(() => lines.add(_PLine(p, 1, p.cost)));
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final suppliers = s.parties.where((p) => p.type == 'supplier').toList();
    final rate = s.settings.vatEnabled ? s.settings.vatRate : 0.0;
    final disc = parseMoney(discountCtl.text) ?? 0;
    final net = sub - disc;
    final vat = (net * rate / 100).round();
    final total = net + vat;
    return PageShell(
      title: t('فاتورة شراء', 'Purchase invoice'),
      maxWidth: 760,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        if (widget.initialNote != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(color: Palette.warn.withValues(alpha: 0.1), child: Row(children: [
              const Icon(Icons.auto_awesome, color: Palette.warn),
              const SizedBox(width: 10),
              Expanded(child: Text(widget.initialNote!)),
            ])),
          ),
        DropdownButtonFormField<String>(
          initialValue: supplierId,
          decoration: InputDecoration(labelText: t('المورد', 'Supplier')),
          items: [for (final p in suppliers) DropdownMenuItem(value: p.id, child: Text(p.name))],
          onChanged: (v) => setState(() => supplierId = v),
        ),
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < lines.length; i++) ...[
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(children: [
                  Row(children: [
                    Expanded(child: Text(lines[i].product.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                    IconButton(onPressed: () => setState(() => lines.removeAt(i)), icon: const Icon(Icons.close, size: 18)),
                  ]),
                  Row(children: [
                    if (lines[i].product.extraUnits.isNotEmpty)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: DropdownButton<int>(
                          value: lines[i].unitIndex,
                          underline: const SizedBox(),
                          items: [
                            DropdownMenuItem(value: 0, child: Text(lines[i].product.baseUnit)),
                            for (var k = 0; k < lines[i].product.extraUnits.length; k++) DropdownMenuItem(value: k + 1, child: Text(lines[i].product.extraUnits[k].name)),
                          ],
                          onChanged: (v) => setState(() {
                            lines[i].unitIndex = v!;
                            lines[i].price = (lines[i].product.cost * lines[i].factor).round();
                          }),
                        ),
                      ),
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('q${lines[i].hashCode}${lines[i].unitIndex}'),
                        initialValue: qty(lines[i].qty),
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: t('الكمية', 'Qty'), isDense: true),
                        onChanged: (v) => setState(() => lines[i].qty = parseNum(v) ?? 0),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        key: ValueKey('p${lines[i].hashCode}${lines[i].unitIndex}'),
                        initialValue: money(lines[i].price).replaceAll(',', ''),
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: t('سعر الوحدة', 'Unit cost'), isDense: true),
                        onChanged: (v) => setState(() => lines[i].price = parseMoney(v) ?? 0),
                      ),
                    ),
                  ]),
                ]),
              ),
              const Divider(),
            ],
            ListTile(leading: const Icon(Icons.add), title: Text(t('إضافة صنف', 'Add item')), onTap: addLine),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'credit', label: Text(t('آجل', 'Credit'))),
                ButtonSegment(value: 'cash', label: Text(t('نقدي', 'Cash'))),
                ButtonSegment(value: 'bank', label: Text(t('بنك', 'Bank'))),
              ],
              selected: {method},
              onSelectionChanged: (v) => setState(() => method = v.first),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Field(t('خصم', 'Discount'), discountCtl, keyboard: TextInputType.number, onChanged: (_) => setState(() {}))),
          const SizedBox(width: 10),
          if (method == 'credit') Expanded(child: Field(t('المدفوع الآن', 'Paid now'), paidCtl, keyboard: TextInputType.number)),
        ]),
        Panel(
          child: Column(children: [
            _kv(t('المجموع', 'Subtotal'), money(sub)),
            if (rate > 0) _kv(t('ضريبة ${pct(rate)}', 'VAT ${pct(rate)}'), money(vat)),
            _kv(t('الإجمالي', 'Total'), money(total, symbol: true), bold: true),
          ]),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: supplierId == null || lines.isEmpty
              ? null
              : () {
                  try {
                    s.addPurchase(
                      partyId: supplierId!,
                      lines: [
                        for (final l in lines)
                          InvoiceLine(productId: l.product.id, name: l.product.name, qty: l.qty, unit: l.unit, factor: l.factor, unitPrice: l.price),
                      ],
                      discount: disc,
                      method: method,
                      paid: method == 'credit' ? (parseMoney(paidCtl.text) ?? 0) : null,
                    );
                    toast(context, t('تم حفظ الفاتورة وتحديث المخزون', 'Invoice saved, stock updated'));
                    Navigator.pop(context);
                  } catch (e) {
                    toast(context, '$e', error: true);
                  }
                },
          icon: const Icon(Icons.check),
          label: Text(t('حفظ الفاتورة', 'Save invoice')),
        ),
      ]),
    );
  }

  Widget _kv(String k, String v, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [Text(k), const Spacer(), Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600, fontSize: bold ? 18 : 14))]),
      );
}
