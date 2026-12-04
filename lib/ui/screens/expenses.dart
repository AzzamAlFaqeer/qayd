import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/insights.dart';
import '../theme.dart';
import '../widgets.dart';

const expenseCategories = ['إيجار', 'كهرباء', 'إنترنت', 'نظافة', 'صيانة', 'مواصلات', 'متفرقات'];

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});
  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  late DateTime from;
  late DateTime to;
  String cat = '';
  bool init = false;

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final today = startOfDay(s.now());
    if (!init) {
      init = true;
      from = DateTime(today.year, today.month, 1);
      to = today;
    }
    final list = s.expenses.where((e) => !e.date.isBefore(from) && e.date.isBefore(to.add(const Duration(days: 1))) && (cat.isEmpty || e.category == cat)).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final total = list.fold(0, (a, e) => a + e.amount);
    final by = Analytics(s).expensesByCategory(from, to.add(const Duration(days: 1)));
    final top = by.entries.isEmpty ? null : by.entries.reduce((a, b) => a.value >= b.value ? a : b);
    final cats = {...expenseCategories, ...s.expenses.map((e) => e.category)}.toList();
    return PageShell(
      title: t('المصروفات', 'Expenses'),
      subtitle: t('${num0(list.length)} مصروف — ${money(total, symbol: true)}', '${num0(list.length)} expenses — ${money(total, symbol: true)}'),
      fab: FloatingActionButton.extended(onPressed: () => _add(context), icon: const Icon(Icons.add), label: Text(t('مصروف', 'Expense'))),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: [
        TileGrid(minWidth: 150, children: [
          StatTile(icon: Icons.payments_outlined, label: t('إجمالي الفترة', 'Period total'), value: money(total), color: Palette.bad),
          StatTile(icon: Icons.pie_chart_outline, label: t('أعلى نوع', 'Top category'), value: top?.key ?? '—', sub: top == null ? null : money(top.value)),
        ]),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: () async {
            final d = await pickDate(context, from);
            if (d != null) setState(() => from = d);
          }, icon: const Icon(Icons.event, size: 18), label: Text(fmtDate(from)))),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: Icon(Icons.arrow_forward, size: 16)),
          Expanded(child: OutlinedButton.icon(onPressed: () async {
            final d = await pickDate(context, to);
            if (d != null) setState(() => to = d);
          }, icon: const Icon(Icons.event, size: 18), label: Text(fmtDate(to)))),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 42,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final c in ['', ...cats])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(label: Text(c.isEmpty ? t('كل الأنواع', 'All types') : c), selected: cat == c, onSelected: (_) => setState(() => cat = c)),
              ),
          ]),
        ),
        if (by.isNotEmpty) ...[
          SectionTitle(t('حسب النوع', 'By category')),
          Panel(child: ShareBars(items: (by.entries.toList()..sort((a, b) => b.value.compareTo(a.value))))),
        ],
        const SizedBox(height: 12),
        Panel(
          padding: EdgeInsets.zero,
          child: list.isEmpty
              ? EmptyState(icon: Icons.receipt_long_outlined, title: t('لا توجد مصروفات', 'No expenses'), hint: t('سجّل أول مصروف ليظهر في التقارير', 'Log your first expense to see it in reports'))
              : Column(children: [
                  for (final e in list.take(100)) ...[
                    ListTile(
                      leading: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(color: Palette.bad.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                        child: const Icon(Icons.receipt, color: Palette.bad, size: 20),
                      ),
                      title: Text(e.category, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${fmtDate(e.date)}${e.note.isEmpty ? '' : '  ·  ${e.note}'}'),
                      trailing: Text(money(e.amount), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    const Divider(),
                  ],
                ]),
        ),
      ]),
    );
  }

  Future<void> _add(BuildContext context) async {
    final s = storeOf(context);
    final amount = TextEditingController();
    final note = TextEditingController();
    final custom = TextEditingController();
    String category = expenseCategories.first;
    String box = 'cash';
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sc) => StatefulBuilder(builder: (sc, set) {
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(sc).bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('مصروف جديد', 'New expense'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 4, children: [
              for (final c in expenseCategories) ChoiceChip(label: Text(c), selected: category == c, onSelected: (_) => set(() => category = c)),
            ]),
            const SizedBox(height: 12),
            Field(t('أو نوع آخر', 'Or another type'), custom),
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
                  s.addExpense(category: custom.text.trim().isEmpty ? category : custom.text.trim(), amount: a, note: note.text.trim(), box: box);
                  Navigator.pop(sc);
                },
                child: Text(t('حفظ', 'Save')),
              ),
            ),
          ]),
        );
      }),
    );
  }
}
