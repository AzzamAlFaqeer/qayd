import 'package:material_ui/material_ui.dart';
import '../../core/export.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../theme.dart';
import '../widgets.dart';

class AccountingScreen extends StatefulWidget {
  const AccountingScreen({super.key});
  @override
  State<AccountingScreen> createState() => _AccountingScreenState();
}

class _AccountingScreenState extends State<AccountingScreen> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    return PageShell(
      title: t('الحسابات', 'Accounting'),
      subtitle: t('دليل الحسابات والقيود اليومية الناتجة تلقائياً', 'Chart of accounts and auto-posted journal entries'),
      actions: [
        IconButton(tooltip: t('تصدير ميزان المراجعة', 'Export trial balance'), onPressed: () => exportText(context, 'trial-balance.csv', trialBalanceCsv(s)), icon: const Icon(Icons.file_download_outlined)),
      ],
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 0, label: Text(t('الحسابات', 'Accounts'))),
            ButtonSegment(value: 1, label: Text(t('القيود (${num0(s.journal.length)})', 'Journal (${num0(s.journal.length)})'))),
            ButtonSegment(value: 2, label: Text(t('ميزان المراجعة', 'Trial balance'))),
          ],
          selected: {tab},
          onSelectionChanged: (v) => setState(() => tab = v.first),
        ),
        const SizedBox(height: 12),
        if (tab == 0) _coa(context, s),
        if (tab == 1) _journal(context, s),
        if (tab == 2) _trial(context, s),
      ]),
    );
  }

  Widget _coa(BuildContext context, s) {
    const groups = [
      ['asset', 'الأصول', 'Assets'],
      ['liability', 'الخصوم', 'Liabilities'],
      ['equity', 'حقوق الملكية', 'Equity'],
      ['revenue', 'الإيرادات', 'Revenue'],
      ['expense', 'المصروفات', 'Expenses'],
    ];
    return Column(children: [
      for (final g in groups) ...[
        Builder(builder: (_) {
          final accts = chartOfAccounts.where((a) => a.type == g[0]).toList();
          final sum = accts.fold<int>(0, (a, x) => a + (s.balance(x.code) as int));
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Panel(
              padding: EdgeInsets.zero,
              child: Column(children: [
                ListTile(
                  title: Text(t(g[1], g[2]), style: const TextStyle(fontWeight: FontWeight.w800)),
                  trailing: Text(money(sum), style: TextStyle(fontWeight: FontWeight.w700, color: mutedOf(context))),
                ),
                const Divider(),
                for (final a in accts) ...[
                  ListTile(
                    dense: true,
                    leading: Text(digits(a.code), style: TextStyle(color: mutedOf(context), fontWeight: FontWeight.w600)),
                    title: Text(accountName(a.code)),
                    trailing: Text(money(s.balance(a.code)), style: TextStyle(fontWeight: FontWeight.w700, color: s.balance(a.code) < 0 ? Palette.bad : null)),
                  ),
                  if (a != accts.last) const Divider(),
                ],
              ]),
            ),
          );
        }),
      ],
    ]);
  }

  Widget _journal(BuildContext context, s) {
    final list = ([...s.journal] as List<JournalEntry>)..sort((a, b) => b.date.compareTo(a.date));
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(children: [
        for (final e in list.take(80)) ...[
          ExpansionTile(
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(e.memo, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${t('قيد', 'JE')} ${digits('#${e.seq}')}  ·  ${fmtDate(e.date)}  ·  ${e.refType}'),
            trailing: Text(money(e.totalDebit), style: const TextStyle(fontWeight: FontWeight.w700)),
            children: [
              for (final l in e.lines)
                ListTile(
                  dense: true,
                  title: Text('${digits(l.account)}  ${accountName(l.account)}'),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(width: 90, child: Text(l.debit > 0 ? money(l.debit) : '', textAlign: TextAlign.end, style: const TextStyle(color: Palette.good, fontWeight: FontWeight.w600))),
                    SizedBox(width: 90, child: Text(l.credit > 0 ? money(l.credit) : '', textAlign: TextAlign.end, style: const TextStyle(color: Palette.bad, fontWeight: FontWeight.w600))),
                  ]),
                ),
            ],
          ),
          const Divider(),
        ],
        if (list.length > 80) Padding(padding: const EdgeInsets.all(12), child: Text(t('يعرض أحدث 80 قيداً', 'Showing the latest 80 entries'), style: TextStyle(color: mutedOf(context)))),
      ]),
    );
  }

  Widget _trial(BuildContext context, s) {
    final rows = s.trialBalance() as List;
    final d = rows.fold<int>(0, (a, r) => a + (r.debit as int));
    final c = rows.fold<int>(0, (a, r) => a + (r.credit as int));
    final ok = d == c;
    return Column(children: [
      Panel(
        color: (ok ? Palette.good : Palette.bad).withValues(alpha: 0.08),
        child: Row(children: [
          Icon(ok ? Icons.verified : Icons.error_outline, color: ok ? Palette.good : Palette.bad),
          const SizedBox(width: 10),
          Expanded(child: Text(ok ? t('الميزان متوازن: المدين = الدائن', 'Balanced: debits equal credits') : t('الميزان غير متوازن', 'Out of balance'), style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      ),
      const SizedBox(height: 12),
      Panel(
        padding: EdgeInsets.zero,
        child: Column(children: [
          ListTile(
            dense: true,
            title: Text(t('الحساب', 'Account'), style: const TextStyle(fontWeight: FontWeight.w700)),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 100, child: Text(t('مدين', 'Debit'), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
              SizedBox(width: 100, child: Text(t('دائن', 'Credit'), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
            ]),
          ),
          const Divider(),
          for (final r in rows) ...[
            ListTile(
              dense: true,
              leading: Text(digits(r.account.code as String), style: TextStyle(color: mutedOf(context))),
              title: Text(accountName(r.account.code as String)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 100, child: Text((r.debit as int) > 0 ? money(r.debit as int) : '—', textAlign: TextAlign.end)),
                SizedBox(width: 100, child: Text((r.credit as int) > 0 ? money(r.credit as int) : '—', textAlign: TextAlign.end)),
              ]),
            ),
            const Divider(),
          ],
          ListTile(
            title: Text(t('الإجمالي', 'Total'), style: const TextStyle(fontWeight: FontWeight.w800)),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(width: 100, child: Text(money(d), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800))),
              SizedBox(width: 100, child: Text(money(c), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800))),
            ]),
          ),
        ]),
      ),
    ]);
  }
}
