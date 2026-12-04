import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/invoice_parser.dart';
import '../../core/models.dart';
import '../../core/store.dart';
import '../theme.dart';
import '../widgets.dart';

class ImportInvoiceScreen extends StatefulWidget {
  const ImportInvoiceScreen({super.key});
  @override
  State<ImportInvoiceScreen> createState() => _ImportInvoiceScreenState();
}

class _ImportInvoiceScreenState extends State<ImportInvoiceScreen> {
  final text = TextEditingController();
  ParsedInvoice? parsed;
  String? supplierId;
  bool createMissing = true;

  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void run(Store s) {
    final p = InvoiceParser(s.products, s.parties).parse(text.text);
    String? sid;
    if (p.supplierName != null) {
      final k = InvoiceParser.key(p.supplierName!);
      for (final x in s.parties.where((x) => x.type == 'supplier')) {
        final xk = InvoiceParser.key(x.name);
        if (xk == k || xk.contains(k) || k.contains(xk)) sid = x.id;
      }
    }
    setState(() {
      parsed = p;
      supplierId = sid;
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final p = parsed;
    final suppliers = s.parties.where((x) => x.type == 'supplier').toList();
    return PageShell(
      title: t('استيراد فاتورة ذكي', 'Smart invoice import'),
      subtitle: t('يقرأ البنود ويُنشئ القيود وحركة المخزون', 'Reads lines, posts journal entries and stock moves'),
      maxWidth: 820,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('نص الفاتورة', 'Invoice text'), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(t('الصق النص الناتج عن مسح الفاتورة أو نسخه من ملف PDF.', 'Paste text from a scan or copy it from a PDF.'), style: TextStyle(color: mutedOf(context), fontSize: 13)),
            const SizedBox(height: 10),
            TextField(controller: text, maxLines: 9, decoration: InputDecoration(hintText: t('مثال:\nالمورد: شركة المنهل\nتاريخ 2026-12-01\nتونة 185 غ  10  3.50  35.00\nالمجموع 35.00', 'Example:\nSupplier: Acme\nDate 2026-12-01\nTuna 185g  10  3.50  35.00\nTotal 35.00'))),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton.icon(onPressed: () => run(s), icon: const Icon(Icons.auto_awesome), label: Text(t('قراءة الفاتورة', 'Read invoice'))),
              OutlinedButton(onPressed: () => setState(() {
                text.text = _sample(s);
                run(s);
              }), child: Text(t('تجربة بمثال', 'Try a sample'))),
            ]),
          ]),
        ),
        if (p != null) ...[
          const SizedBox(height: 12),
          if (p.warnings.contains('no_lines'))
            Panel(color: Palette.bad.withValues(alpha: 0.08), child: Text(t('لم أجد بنوداً. تأكد أن كل سطر فيه الاسم ثم الكمية والسعر.', 'No line items found. Each line should have name, qty and price.')))
          else ...[
            if (p.warnings.contains('sum_mismatch'))
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Panel(color: Palette.warn.withValues(alpha: 0.1), child: Row(children: [
                  const Icon(Icons.warning_amber_rounded, color: Palette.warn),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t('مجموع البنود ${money(p.linesTotal)} لا يطابق إجمالي الفاتورة. راجع البنود قبل الحفظ.', 'Line total ${money(p.linesTotal)} does not match the invoice total. Review lines before saving.'))),
                ])),
              ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                DropdownButtonFormField<String?>(
                  initialValue: supplierId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: t('المورد', 'Supplier'), helperText: p.supplierName == null ? null : t('المقروء: ${p.supplierName}', 'Read: ${p.supplierName}')),
                  items: [
                    DropdownMenuItem(value: null, child: Text(t('اختر المورد', 'Choose supplier'))),
                    for (final x in suppliers) DropdownMenuItem(value: x.id, child: Text(x.name)),
                  ],
                  onChanged: (v) => setState(() => supplierId = v),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  if (p.number != null) Pill('#${p.number}', color: Theme.of(context).colorScheme.primary),
                  if (p.date != null) ...[const SizedBox(width: 8), Pill(fmtDate(p.date!), color: Theme.of(context).colorScheme.primary)],
                  const Spacer(),
                  if (p.total != null) Text(t('الإجمالي المقروء ${money(p.total!)}', 'Read total ${money(p.total!)}'), style: TextStyle(color: mutedOf(context))),
                ]),
              ]),
            ),
            const SizedBox(height: 12),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final l in p.lines) ...[
                  ListTile(
                    title: Text(l.rawName),
                    subtitle: Text(l.productId == null
                        ? t('صنف جديد سيُنشأ', 'New product will be created')
                        : t('مطابق: ${s.product(l.productId)?.name}', 'Matched: ${s.product(l.productId)?.name}')),
                    leading: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: l.confidence >= 0.8 ? Palette.good : (l.confidence >= 0.55 ? Palette.warn : Palette.bad)),
                    ),
                    trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(money(l.total), style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('${qty(l.qty)} × ${money(l.unitPrice)}', style: TextStyle(fontSize: 12, color: mutedOf(context))),
                    ]),
                  ),
                  const Divider(),
                ],
              ]),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: createMissing,
              onChanged: (v) => setState(() => createMissing = v),
              title: Text(t('إنشاء أصناف جديدة للبنود غير المطابقة', 'Create new products for unmatched lines')),
            ),
            FilledButton.icon(
              onPressed: supplierId == null ? null : () => _create(context, s, p),
              icon: const Icon(Icons.check),
              label: Text(t('إنشاء فاتورة الشراء', 'Create purchase invoice')),
            ),
          ],
        ],
      ]),
    );
  }

  void _create(BuildContext context, Store s, ParsedInvoice p) {
    final lines = <InvoiceLine>[];
    for (final l in p.lines) {
      var pid = l.productId;
      if (pid == null) {
        if (!createMissing) continue;
        final np = Product(
          id: s.newProductId(),
          name: l.rawName,
          cost: l.unitPrice,
          price: (l.unitPrice * 1.25).round(),
          category: t('مستورد', 'Imported'),
          baseUnit: t('حبة', 'pc'),
        );
        s.saveProduct(np);
        pid = np.id;
      }
      lines.add(InvoiceLine(productId: pid, name: s.product(pid)!.name, qty: l.qty, unit: s.product(pid)!.baseUnit, unitPrice: l.unitPrice));
    }
    if (lines.isEmpty) return;
    try {
      s.addPurchase(partyId: supplierId!, lines: lines, date: p.date, method: 'credit', note: p.number);
      toast(context, t('أُنشئت فاتورة الشراء وحُدّث المخزون', 'Purchase created, stock and ledger updated'));
      Navigator.pop(context);
    } catch (e) {
      toast(context, '$e', error: true);
    }
  }

  String _sample(Store s) {
    final sup = s.parties.firstWhere((x) => x.type == 'supplier').name;
    final a = s.products[12];
    final b = s.products[16];
    return 'فاتورة ضريبية\nالمورد: $sup\nرقم الفاتورة: SUP-2026-0451\nالتاريخ: 2026-12-01\n'
        'الصنف  الكمية  السعر  الإجمالي\n'
        '${a.name}  10  ${(a.cost / 100).toStringAsFixed(2)}  ${(a.cost * 10 / 100).toStringAsFixed(2)}\n'
        '${b.name}  6  ${(b.cost / 100).toStringAsFixed(2)}  ${(b.cost * 6 / 100).toStringAsFixed(2)}\n'
        'عبوة هدايا رمضان  4  12.50  50.00\n'
        'المجموع  ${((a.cost * 10 + b.cost * 6) / 100 + 50).toStringAsFixed(2)}';
  }
}
