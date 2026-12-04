import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/insights.dart';
import '../../core/models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'inventory.dart' show Avatar;
import 'treasury.dart' show voucherDialog;

class PartiesScreen extends StatefulWidget {
  const PartiesScreen({super.key});
  @override
  State<PartiesScreen> createState() => _PartiesScreenState();
}

class _PartiesScreenState extends State<PartiesScreen> {
  int tab = 0;
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final type = tab == 0 ? 'customer' : 'supplier';
    final q = search.text.trim();
    final list = s.parties.where((p) => p.type == type && (q.isEmpty || p.name.contains(q) || p.phone.contains(normalizeDigits(q)))).toList()
      ..sort((a, b) => s.partyBalance(b).compareTo(s.partyBalance(a)));
    final aging = tab == 0 ? Analytics(s).aging() : <AgingBucket>[];
    final owed = tab == 0 ? s.totalReceivables : s.totalPayables;
    return PageShell(
      title: t('العملاء والموردون', 'Customers & suppliers'),
      subtitle: tab == 0
          ? t('مستحق لنا ${money(owed, symbol: true)}', 'Owed to us ${money(owed, symbol: true)}')
          : t('مستحق للموردين ${money(owed, symbol: true)}', 'We owe ${money(owed, symbol: true)}'),
      fab: FloatingActionButton.extended(
        onPressed: () => editParty(context, null, type),
        icon: const Icon(Icons.add),
        label: Text(tab == 0 ? t('عميل', 'Customer') : t('مورد', 'Supplier')),
      ),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 0, label: Text(t('العملاء', 'Customers')), icon: const Icon(Icons.person_outline, size: 18)),
            ButtonSegment(value: 1, label: Text(t('الموردون', 'Suppliers')), icon: const Icon(Icons.local_shipping_outlined, size: 18)),
          ],
          selected: {tab},
          onSelectionChanged: (v) => setState(() => tab = v.first),
        ),
        const SizedBox(height: 12),
        TextField(controller: search, onChanged: (_) => setState(() {}), decoration: InputDecoration(hintText: t('ابحث بالاسم أو الهاتف', 'Search name or phone'), prefixIcon: const Icon(Icons.search))),
        if (aging.isNotEmpty) ...[
          SectionTitle(t('أعمار الديون', 'Debt aging')),
          Panel(
            child: Column(children: [
              Row(children: [
                _bucket(context, t('0-30', '0-30'), aging.fold(0, (a, b) => a + b.d0), Palette.good),
                _bucket(context, t('31-60', '31-60'), aging.fold(0, (a, b) => a + b.d31), Palette.warn),
                _bucket(context, t('61-90', '61-90'), aging.fold(0, (a, b) => a + b.d61), Palette.terracotta),
                _bucket(context, '90+', aging.fold(0, (a, b) => a + b.d90), Palette.bad),
              ]),
            ]),
          ),
        ],
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: list.isEmpty
              ? EmptyState(icon: Icons.groups_outlined, title: t('لا يوجد سجلات', 'No records'))
              : Column(children: [
                  for (final p in list) ...[
                    ListTile(
                      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StatementScreen(partyId: p.id))),
                      leading: Avatar(p.name),
                      title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(p.phone),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(money(s.partyBalance(p)), style: TextStyle(fontWeight: FontWeight.w800, color: s.partyBalance(p) > 0 ? Palette.bad : null)),
                        Text(s.partyBalance(p) > 0 ? (tab == 0 ? t('عليه', 'owes') : t('له', 'we owe')) : t('مسدد', 'settled'),
                            style: TextStyle(fontSize: 12, color: mutedOf(context))),
                      ]),
                    ),
                    const Divider(),
                  ],
                ]),
        ),
      ]),
    );
  }

  Widget _bucket(BuildContext c, String l, int v, Color col) => Expanded(
        child: Column(children: [
          Text(money(v), style: TextStyle(fontWeight: FontWeight.w800, color: col, fontSize: 16)),
          const SizedBox(height: 2),
          Text(t('$l يوم', '$l d'), style: TextStyle(fontSize: 12, color: mutedOf(c))),
        ]),
      );
}

Future<void> editParty(BuildContext context, Party? existing, String type) async {
  final s = storeOf(context);
  final name = TextEditingController(text: existing?.name ?? '');
  final phone = TextEditingController(text: existing?.phone ?? '');
  final limit = TextEditingController(text: existing == null || existing.creditLimit == 0 ? '' : money(existing.creditLimit).replaceAll(',', ''));
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sc) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(sc).bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(existing == null ? (type == 'customer' ? t('عميل جديد', 'New customer') : t('مورد جديد', 'New supplier')) : t('تعديل', 'Edit'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        Field(t('الاسم', 'Name'), name, autofocus: true),
        Field(t('الهاتف', 'Phone'), phone, keyboard: TextInputType.phone),
        if (type == 'customer') Field(t('حد الائتمان', 'Credit limit'), limit, keyboard: TextInputType.number),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty) return;
              final p = existing ?? Party(id: s.newPartyId(), type: type, name: '');
              p
                ..name = name.text.trim()
                ..phone = phone.text.trim()
                ..creditLimit = parseMoney(limit.text) ?? 0;
              s.saveParty(p);
              Navigator.pop(sc);
            },
            child: Text(t('حفظ', 'Save')),
          ),
        ),
      ]),
    ),
  );
}

class StatementScreen extends StatelessWidget {
  const StatementScreen({super.key, required this.partyId});
  final String partyId;
  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final p = s.party(partyId)!;
    final isCust = p.type == 'customer';
    final acc = isCust ? AccountCodes.receivables : AccountCodes.payables;
    final rows = <_Row>[];
    final entries = [...s.journal]..sort((a, b) => a.date.compareTo(b.date));
    var run = 0;
    for (final e in entries) {
      for (final l in e.lines) {
        if (l.account != acc || l.partyId != partyId) continue;
        // For customers a debit raises what they owe; for suppliers a credit does.
        final delta = isCust ? l.debit - l.credit : l.credit - l.debit;
        run += delta;
        rows.add(_Row(e.date, e.memo, delta, run));
      }
    }
    return PageShell(
      title: p.name,
      subtitle: '${t('كشف حساب', 'Statement')}  ·  ${p.phone}',
      maxWidth: 800,
      actions: [IconButton(onPressed: () => editParty(context, p, p.type), icon: const Icon(Icons.edit_outlined))],
      fab: FloatingActionButton.extended(
        onPressed: () => voucherDialog(context, isCust ? 'receipt' : 'payment', partyId: p.id),
        icon: Icon(isCust ? Icons.south_west : Icons.north_east),
        label: Text(isCust ? t('سند قبض', 'Receipt') : t('سند صرف', 'Payment')),
      ),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: [
        Panel(
          child: Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(isCust ? t('الرصيد المستحق', 'Balance due') : t('المستحق للمورد', 'We owe'), style: TextStyle(color: mutedOf(context))),
              Text(money(run, symbol: true), style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: run > 0 ? Palette.bad : Palette.good)),
            ])),
            if (isCust && p.creditLimit > 0) Pill(t('الحد ${money(p.creditLimit)}', 'Limit ${money(p.creditLimit)}'), color: run > p.creditLimit ? Palette.bad : Palette.good),
          ]),
        ),
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: rows.isEmpty
              ? EmptyState(icon: Icons.description_outlined, title: t('لا توجد حركات', 'No activity'))
              : Column(children: [
                  for (final r in rows.reversed.take(120)) ...[
                    ListTile(
                      dense: true,
                      title: Text(r.memo),
                      subtitle: Text(fmtDate(r.date)),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(money(r.delta, signed: true), style: TextStyle(fontWeight: FontWeight.w700, color: r.delta > 0 ? Palette.bad : Palette.good)),
                        Text(money(r.running), style: TextStyle(fontSize: 12, color: mutedOf(context))),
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

class _Row {
  _Row(this.date, this.memo, this.delta, this.running);
  final DateTime date;
  final String memo;
  final int delta;
  final int running;
}
