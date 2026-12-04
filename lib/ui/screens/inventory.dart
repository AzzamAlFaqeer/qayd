import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/insights.dart';
import '../../core/models.dart';
import '../../core/store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'scan.dart';

Color avatarColor(String s) {
  const cols = [Color(0xFFD2693C), Color(0xFF0E6B66), Color(0xFF5B7DB1), Color(0xFF8A5CA8), Color(0xFFC98A12), Color(0xFF3F8F5B), Color(0xFFB4506B)];
  return cols[s.runes.fold(0, (a, b) => a + b) % cols.length];
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.size = 42});
  final String name;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: avatarColor(name), borderRadius: BorderRadius.circular(12)),
        child: Text(name.isEmpty ? '?' : name.characters.first, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18)),
      );
}

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});
  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final search = TextEditingController();
  String category = '';
  bool lowOnly = false;

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final a = Analytics(s);
    final cats = ['', ...{...s.products.map((p) => p.category)}];
    final q = search.text.trim();
    final list = s.products.where((p) {
      if (category.isNotEmpty && p.category != category) return false;
      if (lowOnly && !p.lowStock) return false;
      if (q.isEmpty) return true;
      return p.name.contains(q) || p.barcode.contains(normalizeDigits(q)) || p.sku.toLowerCase().contains(q.toLowerCase());
    }).toList();
    final units = s.products.fold<double>(0, (x, p) => x + p.stock);
    final lowCount = s.products.where((p) => p.lowStock).length;
    return PageShell(
      title: t('المخزون', 'Inventory'),
      subtitle: t('${num0(s.products.length)} صنف — ${money(s.inventoryValue, symbol: true)} تكلفة', '${num0(s.products.length)} items — ${money(s.inventoryValue, symbol: true)} at cost'),
      actions: [
        IconButton(tooltip: t('جرد', 'Stocktake'), onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StocktakeScreen())), icon: const Icon(Icons.fact_check_outlined)),
        IconButton(tooltip: t('مسح باركود', 'Scan'), onPressed: () async {
          final code = await scanBarcode(context);
          if (code != null && context.mounted) {
            final p = s.productByBarcode(code);
            if (p == null) {
              toast(context, t('لا يوجد صنف', 'No product found'), error: true);
            } else {
              editProduct(context, p);
            }
          }
        }, icon: const Icon(Icons.qr_code_scanner)),
      ],
      fab: FloatingActionButton.extended(
        onPressed: () => editProduct(context, null),
        icon: const Icon(Icons.add),
        label: Text(t('صنف', 'Product')),
      ),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: [
        TileGrid(minWidth: 140, children: [
          StatTile(icon: Icons.category_outlined, label: t('أصناف', 'Items'), value: num0(s.products.length)),
          StatTile(icon: Icons.numbers, label: t('وحدات', 'Units'), value: num0(units)),
          StatTile(icon: Icons.warning_amber_rounded, label: t('تحت الحد', 'Below minimum'), value: num0(lowCount), color: lowCount > 0 ? Palette.warn : Palette.good),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: t('ابحث بالاسم أو الكود أو الباركود', 'Search name, code or barcode'), prefixIcon: const Icon(Icons.search)),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 42,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: FilterChip(label: Text(t('تحت الحد', 'Low stock')), selected: lowOnly, onSelected: (v) => setState(() => lowOnly = v), avatar: const Icon(Icons.warning_amber_rounded, size: 16)),
            ),
            for (final c in cats)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(label: Text(c.isEmpty ? t('الكل', 'All') : c), selected: category == c, onSelected: (_) => setState(() => category = c)),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Panel(
          padding: EdgeInsets.zero,
          child: list.isEmpty
              ? EmptyState(icon: Icons.inventory_2_outlined, title: t('لا توجد أصناف', 'No products'))
              : Column(children: [
                  for (final p in list) ...[
                    ListTile(
                      onTap: () => editProduct(context, p),
                      leading: Avatar(p.name),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${p.sku}  ·  ${p.barcode}\n${t('تكلفة', 'cost')} ${money(p.cost)}  ·  ${_days(a, p)}'),
                      isThreeLine: true,
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(money(p.price), style: const TextStyle(fontWeight: FontWeight.w800)),
                        Pill('${qty(p.stock)} ${p.baseUnit}', color: p.stock <= 0 ? Palette.bad : (p.lowStock ? Palette.warn : Palette.good)),
                      ]),
                    ),
                    const Divider(),
                  ],
                ]),
        ),
      ]),
    );
  }

  String _days(Analytics a, Product p) {
    final d = a.daysLeft(p);
    if (d == null) return t('لا مبيعات حديثة', 'no recent sales');
    return t('يكفي ${num0(d)} يوم', '${num0(d)} days left');
  }
}

Future<void> editProduct(BuildContext context, Product? existing) async {
  final s = storeOf(context);
  final name = TextEditingController(text: existing?.name ?? '');
  final sku = TextEditingController(text: existing?.sku ?? '');
  final barcode = TextEditingController(text: existing?.barcode ?? '');
  final category = TextEditingController(text: existing?.category ?? '');
  final unit = TextEditingController(text: existing?.baseUnit ?? t('حبة', 'pc'));
  final cost = TextEditingController(text: existing == null ? '' : money(existing.cost).replaceAll(',', ''));
  final price = TextEditingController(text: existing == null ? '' : money(existing.price).replaceAll(',', ''));
  final minStock = TextEditingController(text: existing == null ? '0' : qty(existing.minStock));
  final stock = TextEditingController(text: '0');
  final cartonName = TextEditingController(text: existing?.extraUnits.firstOrNull?.name ?? '');
  final cartonQty = TextEditingController(text: existing?.extraUnits.firstOrNull == null ? '' : qty(existing!.extraUnits.first.factor));
  final cartonPrice = TextEditingController(text: existing?.extraUnits.firstOrNull == null ? '' : money(existing!.extraUnits.first.price).replaceAll(',', ''));
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sc) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(sc).bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(existing == null ? t('صنف جديد', 'New product') : t('تعديل صنف', 'Edit product'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          Field(t('الاسم', 'Name'), name),
          Row(children: [
            Expanded(child: Field(t('الكود', 'SKU'), sku)),
            const SizedBox(width: 10),
            Expanded(child: Field(t('الباركود', 'Barcode'), barcode, keyboard: TextInputType.number)),
          ]),
          Row(children: [
            Expanded(child: Field(t('التصنيف', 'Category'), category)),
            const SizedBox(width: 10),
            Expanded(child: Field(t('الوحدة', 'Unit'), unit)),
          ]),
          Row(children: [
            Expanded(child: Field(t('التكلفة', 'Cost'), cost, keyboard: TextInputType.number)),
            const SizedBox(width: 10),
            Expanded(child: Field(t('سعر البيع', 'Price'), price, keyboard: TextInputType.number)),
          ]),
          Row(children: [
            Expanded(child: Field(t('الحد الأدنى', 'Minimum'), minStock, keyboard: TextInputType.number)),
            const SizedBox(width: 10),
            if (existing == null) Expanded(child: Field(t('رصيد افتتاحي', 'Opening stock'), stock, keyboard: TextInputType.number)) else const Spacer(),
          ]),
          Text(t('وحدة إضافية (اختياري)', 'Extra unit (optional)'), style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Field(t('الاسم', 'Name'), cartonName)),
            const SizedBox(width: 10),
            Expanded(child: Field(t('العدد', 'Qty'), cartonQty, keyboard: TextInputType.number)),
            const SizedBox(width: 10),
            Expanded(child: Field(t('السعر', 'Price'), cartonPrice, keyboard: TextInputType.number)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            if (existing != null)
              OutlinedButton.icon(
                onPressed: () => _deleteProduct(sc, s, existing),
                icon: const Icon(Icons.delete_outline, color: Palette.bad),
                label: Text(t('حذف', 'Delete'), style: const TextStyle(color: Palette.bad)),
              ),
            const Spacer(),
            FilledButton(
              onPressed: () {
                if (name.text.trim().isEmpty) {
                  toast(sc, t('الاسم مطلوب', 'Name is required'), error: true);
                  return;
                }
                final extra = <ProductUnit>[];
                final f = parseNum(cartonQty.text);
                if (cartonName.text.trim().isNotEmpty && f != null && f > 1) {
                  extra.add(ProductUnit(cartonName.text.trim(), f, parseMoney(cartonPrice.text) ?? ((parseMoney(price.text) ?? 0) * f).round()));
                }
                final p = existing ?? Product(id: s.newProductId(), name: '');
                p
                  ..name = name.text.trim()
                  ..sku = sku.text.trim()
                  ..barcode = normalizeDigits(barcode.text.trim())
                  ..category = category.text.trim()
                  ..baseUnit = unit.text.trim()
                  ..cost = parseMoney(cost.text) ?? 0
                  ..price = parseMoney(price.text) ?? 0
                  ..minStock = parseNum(minStock.text) ?? 0
                  ..extraUnits = extra;
                s.saveProduct(p);
                final open = parseNum(stock.text) ?? 0;
                if (existing == null && open > 0) s.openingStock(p, open);
                Navigator.pop(sc);
              },
              child: Text(t('حفظ', 'Save')),
            ),
          ]),
        ]),
      ),
    ),
  );
}

Future<void> _deleteProduct(BuildContext c, Store s, Product p) async {
  if (s.invoices.any((i) => i.lines.any((l) => l.productId == p.id)) || p.stock != 0) {
    toast(c, t('لا يمكن حذف صنف له حركة أو رصيد', 'Cannot delete a product with history or stock'), error: true);
    return;
  }
  if (await confirm(c, t('حذف ${p.name}؟', 'Delete ${p.name}?'), danger: true)) {
    s.products.removeWhere((x) => x.id == p.id);
    s.touch();
    if (c.mounted) Navigator.pop(c);
  }
}

class StocktakeScreen extends StatefulWidget {
  const StocktakeScreen({super.key});
  @override
  State<StocktakeScreen> createState() => _StocktakeScreenState();
}

class _StocktakeScreenState extends State<StocktakeScreen> {
  final counts = <String, TextEditingController>{};
  @override
  void dispose() {
    for (final c in counts.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    int variance() {
      var v = 0;
      counts.forEach((id, c) {
        final p = s.product(id);
        final n = parseNum(c.text);
        if (p != null && n != null) v += ((n - p.stock) * p.cost).round();
      });
      return v;
    }

    return PageShell(
      title: t('الجرد', 'Stocktake'),
      subtitle: t('أدخل الكميات الفعلية وسيُحسب الفرق', 'Enter counted quantities; variances are posted'),
      maxWidth: 760,
      child: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
            Panel(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final p in s.products) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(children: [
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(t('بالنظام ${qty(p.stock)}', 'System ${qty(p.stock)}'), style: TextStyle(fontSize: 12, color: mutedOf(context))),
                      ])),
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: counts.putIfAbsent(p.id, () => TextEditingController()),
                          keyboardType: TextInputType.number,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(isDense: true, hintText: t('الفعلي', 'Counted')),
                        ),
                      ),
                    ]),
                  ),
                  const Divider(),
                ],
              ]),
            ),
          ]),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Text(t('الفرق: ${money(variance(), symbol: true, signed: true)}', 'Variance: ${money(variance(), symbol: true, signed: true)}'),
                  style: TextStyle(fontWeight: FontWeight.w700, color: variance() < 0 ? Palette.bad : Palette.good)),
              const Spacer(),
              FilledButton(
                onPressed: () {
                  final m = <String, double>{};
                  counts.forEach((id, c) {
                    final n = parseNum(c.text);
                    if (n != null) m[id] = n;
                  });
                  if (m.isEmpty) return;
                  s.stocktake(m);
                  toast(context, t('تم اعتماد الجرد', 'Stocktake applied'));
                  Navigator.pop(context);
                },
                child: Text(t('اعتماد', 'Apply')),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
