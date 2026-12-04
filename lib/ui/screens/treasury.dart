import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../theme.dart';
import '../widgets.dart';

class TreasuryScreen extends StatefulWidget {
  const TreasuryScreen({super.key});
  @override
  State<TreasuryScreen> createState() => _TreasuryScreenState();
}

class _TreasuryScreenState extends State<TreasuryScreen> {
  String tab = 'all';
  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final today = startOfDay(s.now());
    final tomorrow = today.add(const Duration(days: 1));
    // Cash movements today come straight from the ledger (cash + bank).
    var inToday = 0, outToday = 0;
    for (final e in s.journal) {
      if (e.date.isBefore(today) || !e.date.isBefore(tomorrow)) continue;
      for (final l in e.lines) {
        if (l.account == AccountCodes.cash || l.account == AccountCodes.bank) {
          inToday += l.debit;
          outToday += l.credit;
        }
      }
    }
    final vs = s.vouchers.where((v) => tab == 'all' || v.type == tab).toList()..sort((a, b) => b.date.compareTo(a.date));
    return PageShell(
      title: t('الخزينة', 'Treasury'),
      subtitle: t('سندات القبض والصرف والرصيد النقدي', 'Receipts, payments and cash balance'),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Palette.tealDark, Palette.teal]),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('الرصيد النقدي الحالي', 'Current cash balance'), style: const TextStyle(color: Colors.white70)),
            const SizedBox(height: 4),
            Text(money(s.cashBalance + s.bankBalance, symbol: true), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Row(children: [
              _mini(t('الصندوق', 'Cash box'), money(s.cashBalance)),
              _mini(t('البنك', 'Bank'), money(s.bankBalance)),
              _mini(t('داخل اليوم', 'In today'), money(inToday)),
              _mini(t('خارج اليوم', 'Out today'), money(outToday)),
            ]),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Palette.good),
              onPressed: () => voucherDialog(context, 'receipt'),
              icon: const Icon(Icons.south_west),
              label: Text(t('سند قبض', 'Receipt voucher')),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: Palette.bad),
              onPressed: () => voucherDialog(context, 'payment'),
              icon: const Icon(Icons.north_east),
              label: Text(t('سند صرف', 'Payment voucher')),
            ),
          ),
        ]),
        const SizedBox(height: 14),
        SegmentedButton<String>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 'all', label: Text(t('الكل', 'All'))),
            ButtonSegment(value: 'receipt', label: Text(t('قبض', 'Receipts'))),
            ButtonSegment(value: 'payment', label: Text(t('صرف', 'Payments'))),
          ],
          selected: {tab},
          onSelectionChanged: (v) => setState(() => tab = v.first),
        ),
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: vs.isEmpty
              ? EmptyState(icon: Icons.receipt_outlined, title: t('لا توجد سندات', 'No vouchers'))
              : Column(children: [
                  for (final v in vs.take(100)) ...[
                    ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: (v.type == 'receipt' ? Palette.good : Palette.bad).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                        child: Icon(v.type == 'receipt' ? Icons.south_west : Icons.north_east, color: v.type == 'receipt' ? Palette.good : Palette.bad, size: 20),
                      ),
                      title: Text(v.partyName.isEmpty ? (v.note.isEmpty ? t('بدون طرف', 'No party') : v.note) : v.partyName, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${v.number}  ·  ${fmtDate(v.date)}  ·  ${methodLabel(v.box)}'),
                      trailing: Text('${v.type == 'receipt' ? '+' : '-'}${money(v.amount)}', style: TextStyle(fontWeight: FontWeight.w800, color: v.type == 'receipt' ? Palette.good : Palette.bad)),
                    ),
                    const Divider(),
                  ],
                ]),
        ),
      ]),
    );
  }

  Widget _mini(String l, String v) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l, style: const TextStyle(color: Colors.white60, fontSize: 11)),
          FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
        ]),
      );
}

Future<void> voucherDialog(BuildContext context, String type, {String? partyId}) async {
  final s = storeOf(context);
  final amount = TextEditingController();
  final note = TextEditingController();
  String? pid = partyId;
  String box = 'cash';
  final wantType = type == 'receipt' ? 'customer' : 'supplier';
  final parties = s.parties.where((p) => p.type == wantType).toList();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sc) => StatefulBuilder(builder: (sc, set) {
      return Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(sc).bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(type == 'receipt' ? t('سند قبض', 'Receipt voucher') : t('سند صرف', 'Payment voucher'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          DropdownButtonFormField<String?>(
            initialValue: pid,
            isExpanded: true,
            decoration: InputDecoration(labelText: wantType == 'customer' ? t('العميل', 'Customer') : t('المورد', 'Supplier')),
            items: [
              DropdownMenuItem(value: null, child: Text(t('بدون طرف', 'No party'))),
              for (final p in parties) DropdownMenuItem(value: p.id, child: Text('${p.name}  (${money(s.partyBalance(p))})')),
            ],
            onChanged: (v) => set(() => pid = v),
          ),
          const SizedBox(height: 12),
          Field(t('المبلغ', 'Amount'), amount, keyboard: TextInputType.number, autofocus: true),
          Field(t('ملاحظة', 'Note'), note),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'cash', label: Text(t('الصندوق', 'Cash'))),
              ButtonSegment(value: 'bank', label: Text(t('البنك', 'Bank'))),
            ],
            selected: {box},
            onSelectionChanged: (v) => set(() => box = v.first),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () {
                final a = parseMoney(amount.text);
                if (a == null || a <= 0) {
                  toast(sc, t('أدخل مبلغاً صحيحاً', 'Enter a valid amount'), error: true);
                  return;
                }
                s.addVoucher(type: type, partyId: pid, amount: a, note: note.text.trim(), box: box);
                Navigator.pop(sc);
                toast(context, t('تم حفظ السند', 'Voucher saved'));
              },
              child: Text(t('حفظ', 'Save')),
            ),
          ),
        ]),
      );
    }),
  );
}
