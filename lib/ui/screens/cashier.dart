import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'sales.dart';
import 'scan.dart';

class CartLine {
  CartLine(this.product, {this.unitIndex = 0, this.qty = 1});
  final Product product;
  int unitIndex; // 0 = base unit, 1.. = extraUnits[i-1]
  double qty;
  String get unitName => unitIndex == 0 ? product.baseUnit : product.extraUnits[unitIndex - 1].name;
  double get factor => unitIndex == 0 ? 1 : product.extraUnits[unitIndex - 1].factor;
  int get unitPrice => unitIndex == 0 ? product.price : product.extraUnits[unitIndex - 1].price;
  int get total => (qty * unitPrice).round();
  InvoiceLine toLine() => InvoiceLine(
      productId: product.id,
      name: product.name,
      qty: qty,
      unit: unitName,
      factor: factor,
      unitPrice: unitPrice,
      unitCost: (product.cost * factor).round());
}

class HeldCart {
  HeldCart(this.lines, this.customerId, this.at);
  final List<CartLine> lines;
  final String? customerId;
  final DateTime at;
}

class CashierScreen extends StatefulWidget {
  const CashierScreen({super.key});
  @override
  State<CashierScreen> createState() => _CashierScreenState();
}

class _CashierScreenState extends State<CashierScreen> {
  final cart = <CartLine>[];
  final held = <HeldCart>[];
  final search = TextEditingController();
  final barcode = TextEditingController();
  final discount = TextEditingController();
  final paidCtl = TextEditingController();
  String category = '';
  String? customerId;
  String method = 'cash';

  @override
  void dispose() {
    search.dispose();
    barcode.dispose();
    discount.dispose();
    paidCtl.dispose();
    super.dispose();
  }

  void add(Product p, {double q = 1}) {
    setState(() {
      final i = cart.indexWhere((l) => l.product.id == p.id && l.unitIndex == 0);
      if (i >= 0) {
        cart[i].qty += q;
      } else {
        cart.add(CartLine(p, qty: q));
      }
    });
  }

  int get discountCents => parseMoney(discount.text) ?? 0;
  int get subtotal => cart.fold(0, (a, l) => a + l.total);

  void clear() => setState(() {
        cart.clear();
        discount.clear();
        paidCtl.clear();
        customerId = null;
        method = 'cash';
      });

  Future<void> scanCode() async {
    final code = await scanBarcode(context);
    if (code == null || !mounted) return;
    _byCode(code);
  }

  void _byCode(String code) {
    final p = storeOf(context).productByBarcode(code);
    if (p == null) {
      toast(context, t('لا يوجد صنف بهذا الباركود', 'No product with this barcode'), error: true);
    } else {
      add(p);
      barcode.clear();
    }
  }

  Future<void> checkout(Store s) async {
    final rate = s.settings.vatEnabled ? s.settings.vatRate : 0.0;
    final net = subtotal - discountCents;
    final total = net + (net * rate / 100).round();
    int? paid;
    if (method == 'credit') paid = parseMoney(paidCtl.text) ?? 0;
    try {
      final inv = s.addSale(
        partyId: customerId,
        lines: cart.map((l) => l.toLine()).toList(),
        discount: discountCents,
        method: method,
        paid: paid,
      );
      clear();
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dc) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Palette.good, size: 48),
          title: Text(t('تمت العملية', 'Sale completed')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(inv.number, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(money(total, symbol: true), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          ]),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dc);
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => InvoiceDetailScreen(invoiceId: inv.id)));
              },
              child: Text(t('عرض الفاتورة', 'View invoice')),
            ),
            FilledButton(onPressed: () => Navigator.pop(dc), child: Text(t('عملية جديدة', 'New sale'))),
          ],
        ),
      );
    } on StockError catch (e) {
      if (!mounted) return;
      toast(context, t('المخزون غير كاف: ${e.productName}', 'Not enough stock: ${e.productName}'), error: true);
    } on ArgumentError catch (e) {
      if (!mounted) return;
      toast(context, e.message.toString().contains('customer') ? t('اختر العميل للبيع الآجل', 'Pick a customer for credit sales') : e.message.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final wide = isWide(context);
    final cats = ['', ...{...s.products.map((p) => p.category)}];
    final q = search.text.trim();
    final items = s.products.where((p) {
      if (category.isNotEmpty && p.category != category) return false;
      if (q.isEmpty) return true;
      return p.name.contains(q) || p.barcode.contains(q) || p.sku.toLowerCase().contains(q.toLowerCase());
    }).toList();

    final catalog = Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: search,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(hintText: t('ابحث عن صنف', 'Search products'), prefixIcon: const Icon(Icons.search)),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: wide ? 200 : 0,
            child: wide
                ? TextField(
                    controller: barcode,
                    onSubmitted: _byCode,
                    decoration: InputDecoration(hintText: t('باركود', 'Barcode'), prefixIcon: const Icon(Icons.qr_code_2)),
                  )
                : null,
          ),
          const SizedBox(width: 8),
          IconButton.filledTonal(onPressed: scanCode, icon: const Icon(Icons.qr_code_scanner), tooltip: t('مسح باركود', 'Scan barcode')),
        ]),
      ),
      SizedBox(
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
          for (final c in cats)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text(c.isEmpty ? t('الكل', 'All') : c),
                selected: category == c,
                onSelected: (_) => setState(() => category = c),
              ),
            ),
        ]),
      ),
      Expanded(
        child: GridView.builder(
          padding: EdgeInsets.fromLTRB(16, 12, 16, wide ? 16 : 90),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 170, mainAxisExtent: 108, crossAxisSpacing: 10, mainAxisSpacing: 10),
          itemCount: items.length,
          itemBuilder: (_, i) {
            final p = items[i];
            final inCart = cart.where((l) => l.product.id == p.id).fold<double>(0, (a, l) => a + l.qty * l.factor);
            final out = p.stock - inCart <= 0;
            return Panel(
              onTap: out ? null : () => add(p),
              padding: const EdgeInsets.all(10),
              color: out ? Theme.of(context).disabledColor.withValues(alpha: 0.06) : null,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.25))),
                Row(children: [
                  Text(money(p.price), style: TextStyle(fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
                  const Spacer(),
                  Text(out ? t('نفد', 'Out') : '${qty(p.stock - inCart)}',
                      style: TextStyle(fontSize: 12, color: out ? Palette.bad : mutedOf(context))),
                ]),
              ]),
            );
          },
        ),
      ),
    ]);

    final cartPanel = _CartPanel(
      state: this,
      store: s,
      onCheckout: () => checkout(s),
    );

    final heldBtn = held.isEmpty
        ? null
        : TextButton.icon(
            onPressed: () => _resume(),
            icon: const Icon(Icons.pause_circle_outline),
            label: Text(t('المعلّقة (${num0(held.length)})', 'Held (${num0(held.length)})')),
          );

    return PageShell(
      title: t('الكاشير', 'Cashier'),
      maxWidth: 1400,
      actions: [?heldBtn],
      child: wide
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: catalog),
              SizedBox(width: 400, child: Padding(padding: const EdgeInsets.fromLTRB(0, 4, 16, 16), child: cartPanel)),
            ])
          : Stack(children: [
              catalog,
              if (cart.isNotEmpty)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 12,
                  child: FilledButton(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      useSafeArea: true,
                      showDragHandle: true,
                      builder: (_) => StatefulBuilder(builder: (c, set) {
                        return SizedBox(
                          height: MediaQuery.sizeOf(c).height * 0.88,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: _CartPanel(state: this, store: s, onCheckout: () {
                              Navigator.pop(c);
                              checkout(s);
                            }, refresh: () => set(() {})),
                          ),
                        );
                      }),
                    ),
                    child: Row(children: [
                      const Icon(Icons.shopping_basket_outlined),
                      const SizedBox(width: 10),
                      Text(t('السلة (${num0(cart.length)})', 'Cart (${num0(cart.length)})')),
                      const Spacer(),
                      Text(money(subtotal - discountCents, symbol: true)),
                    ]),
                  ),
                ),
            ]),
    );
  }

  void _resume() {
    showModalBottomSheet<void>(
      context: context,
      builder: (c) => ListView(shrinkWrap: true, children: [
        for (var i = 0; i < held.length; i++)
          ListTile(
            leading: const Icon(Icons.pause_circle_outline),
            title: Text(t('${num0(held[i].lines.length)} أصناف', '${num0(held[i].lines.length)} items')),
            subtitle: Text(fmtTime(held[i].at)),
            trailing: Text(money(held[i].lines.fold(0, (a, l) => a + l.total))),
            onTap: () {
              final h = held.removeAt(i);
              Navigator.pop(c);
              setState(() {
                cart
                  ..clear()
                  ..addAll(h.lines);
                customerId = h.customerId;
              });
            },
          ),
      ]),
    );
  }
}

class _CartPanel extends StatefulWidget {
  const _CartPanel({required this.state, required this.store, required this.onCheckout, this.refresh});
  final _CashierScreenState state;
  final Store store;
  final VoidCallback onCheckout;
  final VoidCallback? refresh;
  @override
  State<_CartPanel> createState() => _CartPanelState();
}

class _CartPanelState extends State<_CartPanel> {
  void _u(VoidCallback f) {
    widget.state.setState(f);
    setState(() {});
    widget.refresh?.call();
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    final s = widget.store;
    final rate = s.settings.vatEnabled ? s.settings.vatRate : 0.0;
    final sub = st.subtotal;
    final disc = st.discountCents;
    final net = sub - disc;
    final vat = (net * rate / 100).round();
    final total = net + vat;
    final customers = s.parties.where((p) => p.type == 'customer').toList();
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
          child: Row(children: [
            Text(t('السلة', 'Cart'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const Spacer(),
            IconButton(
              tooltip: t('تعليق', 'Hold'),
              onPressed: st.cart.isEmpty
                  ? null
                  : () {
                      st.held.add(HeldCart(List.of(st.cart), st.customerId, DateTime.now()));
                      _u(st.clear);
                    },
              icon: const Icon(Icons.pause_circle_outline),
            ),
            IconButton(
              tooltip: t('تفريغ', 'Clear'),
              onPressed: st.cart.isEmpty ? null : () => _u(st.clear),
              icon: const Icon(Icons.delete_outline),
            ),
          ]),
        ),
        const Divider(),
        Expanded(
          child: st.cart.isEmpty
              ? EmptyState(icon: Icons.shopping_basket_outlined, title: t('السلة فارغة', 'Cart is empty'), hint: t('اضغط على صنف لإضافته', 'Tap a product to add it'))
              : ListView.separated(
                  itemCount: st.cart.length,
                  separatorBuilder: (_, _) => const Divider(),
                  itemBuilder: (_, i) {
                    final l = st.cart[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Column(children: [
                        Row(children: [
                          Expanded(child: Text(l.product.name, style: const TextStyle(fontWeight: FontWeight.w600))),
                          Text(money(l.total), style: const TextStyle(fontWeight: FontWeight.w700)),
                        ]),
                        Row(children: [
                          if (l.product.extraUnits.isNotEmpty)
                            PopupMenuButton<int>(
                              onSelected: (u) => _u(() => l.unitIndex = u),
                              itemBuilder: (_) => [
                                PopupMenuItem(value: 0, child: Text('${l.product.baseUnit}  ·  ${money(l.product.price)}')),
                                for (var k = 0; k < l.product.extraUnits.length; k++)
                                  PopupMenuItem(value: k + 1, child: Text('${l.product.extraUnits[k].name}  ·  ${money(l.product.extraUnits[k].price)}')),
                              ],
                              child: Pill('${l.unitName}', color: Theme.of(context).colorScheme.primary),
                            )
                          else
                            Text(l.unitName, style: TextStyle(color: mutedOf(context))),
                          const SizedBox(width: 8),
                          Text('× ${money(l.unitPrice)}', style: TextStyle(color: mutedOf(context), fontSize: 12)),
                          const Spacer(),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _u(() {
                              l.qty -= 1;
                              if (l.qty <= 0) st.cart.remove(l);
                            }),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                          Text(qty(l.qty), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _u(() {
                              final other = st.cart.where((x) => x.product.id == l.product.id && x != l).fold<double>(0, (a, x) => a + x.qty * x.factor);
                              if ((l.qty + 1) * l.factor + other <= l.product.stock) {
                                l.qty += 1;
                              } else {
                                toast(context, t('المخزون غير كاف', 'Not enough stock'), error: true);
                              }
                            }),
                            icon: const Icon(Icons.add_circle_outline),
                          ),
                        ]),
                      ]),
                    );
                  },
                ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.all(14),
          child: Column(children: [
            Row(children: [
              Expanded(
                child: DropdownButtonFormField<String?>(
                  initialValue: st.customerId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: t('العميل', 'Customer'), isDense: true),
                  items: [
                    DropdownMenuItem(value: null, child: Text(t('عميل نقدي', 'Walk-in'))),
                    for (final c in customers) DropdownMenuItem(value: c.id, child: Text(c.name, overflow: TextOverflow.ellipsis)),
                  ],
                  onChanged: (v) => _u(() => st.customerId = v),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 110,
                child: TextField(
                  controller: st.discount,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => _u(() {}),
                  decoration: InputDecoration(labelText: t('خصم', 'Discount'), isDense: true),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'cash', label: Text(t('نقدي', 'Cash')), icon: const Icon(Icons.payments_outlined, size: 18)),
                ButtonSegment(value: 'card', label: Text(t('بطاقة', 'Card')), icon: const Icon(Icons.credit_card, size: 18)),
                ButtonSegment(value: 'credit', label: Text(t('آجل', 'Credit')), icon: const Icon(Icons.schedule, size: 18)),
              ],
              selected: {st.method},
              onSelectionChanged: (v) => _u(() => st.method = v.first),
            ),
            if (st.method == 'credit') ...[
              const SizedBox(height: 10),
              TextField(
                controller: st.paidCtl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: t('المدفوع الآن (اختياري)', 'Paid now (optional)'), isDense: true),
              ),
            ],
            const SizedBox(height: 12),
            _row(t('المجموع', 'Subtotal'), money(sub)),
            if (disc > 0) _row(t('الخصم', 'Discount'), '-${money(disc)}'),
            if (rate > 0) _row(t('ضريبة ${pct(rate)}', 'VAT ${pct(rate)}'), money(vat)),
            const SizedBox(height: 4),
            Row(children: [
              Text(t('الإجمالي', 'Total'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const Spacer(),
              Text(money(total, symbol: true), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: st.cart.isEmpty ? null : widget.onCheckout,
                icon: const Icon(Icons.check),
                label: Text(t('إتمام البيع', 'Complete sale')),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _row(String a, String b) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(children: [Text(a, style: TextStyle(color: mutedOf(context))), const Spacer(), Text(b)]),
      );
}
