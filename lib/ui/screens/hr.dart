import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/models.dart';
import '../../core/store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'inventory.dart' show Avatar;

class HrScreen extends StatefulWidget {
  const HrScreen({super.key});
  @override
  State<HrScreen> createState() => _HrScreenState();
}

class _HrScreenState extends State<HrScreen> {
  int tab = 0;
  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final payroll = s.employees.fold(0, (a, e) => a + e.salary);
    return PageShell(
      title: t('الموارد البشرية', 'Human resources'),
      subtitle: t('${num0(s.employees.length)} موظفين — الرواتب ${money(payroll, symbol: true)}', '${num0(s.employees.length)} employees — payroll ${money(payroll, symbol: true)}'),
      fab: tab == 0 ? FloatingActionButton.extended(onPressed: () => editEmployee(context, null), icon: const Icon(Icons.add), label: Text(t('موظف', 'Employee'))) : null,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: 0, label: Text(t('الموظفون', 'Staff'))),
            ButtonSegment(value: 1, label: Text(t('الحضور', 'Attendance'))),
            ButtonSegment(value: 2, label: Text(t('الرواتب', 'Payroll'))),
          ],
          selected: {tab},
          onSelectionChanged: (v) => setState(() => tab = v.first),
        ),
        const SizedBox(height: 12),
        if (tab == 0) _staff(context, s),
        if (tab == 1) _attendance(context, s),
        if (tab == 2) _payroll(context, s),
      ]),
    );
  }

  Widget _staff(BuildContext context, Store s) => Panel(
        padding: EdgeInsets.zero,
        child: s.employees.isEmpty
            ? EmptyState(icon: Icons.badge_outlined, title: t('لا يوجد موظفون', 'No employees'))
            : Column(children: [
                for (final e in s.employees) ...[
                  ListTile(
                    leading: Avatar(e.name),
                    title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${e.role}  ·  ${e.phone}'),
                    trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text(money(e.salary), style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(t('الراتب', 'Salary'), style: TextStyle(fontSize: 12, color: mutedOf(context))),
                    ]),
                    onTap: () => editEmployee(context, e),
                  ),
                  const Divider(),
                ],
              ]),
      );

  Widget _attendance(BuildContext context, Store s) {
    final today = startOfDay(s.now());
    final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
    final month = Store.monthKey(today);
    Color col(String? st) => switch (st) {
          'present' => Palette.good,
          'late' => Palette.warn,
          'absent' => Palette.bad,
          'leave' => Palette.teal,
          _ => Colors.grey,
        };
    String lab(String? st) => switch (st) {
          'present' => t('حاضر', 'P'),
          'late' => t('متأخر', 'L'),
          'absent' => t('غائب', 'A'),
          'leave' => t('إجازة', 'V'),
          _ => '·',
        };
    return Column(children: [
      Panel(
        child: Row(children: [
          for (final e in {'present': t('حاضر', 'Present'), 'late': t('متأخر', 'Late'), 'absent': t('غائب', 'Absent'), 'leave': t('إجازة', 'Leave')}.entries)
            Expanded(child: Row(children: [Container(width: 10, height: 10, decoration: BoxDecoration(color: col(e.key), shape: BoxShape.circle)), const SizedBox(width: 6), Flexible(child: Text(e.value, style: const TextStyle(fontSize: 12)))])),
        ]),
      ),
      const SizedBox(height: 12),
      Panel(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(children: [
          Row(children: [
            const SizedBox(width: 140),
            for (final d in days) Expanded(child: Center(child: Text(weekdayName(d.weekday).characters.take(Fmt.ar ? 4 : 3).toString(), style: TextStyle(fontSize: 11, color: mutedOf(context))))),
          ]),
          for (final e in s.employees)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                SizedBox(
                  width: 140,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(e.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ),
                for (final d in days)
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        final st = await showModalBottomSheet<String>(
                          context: context,
                          builder: (c) => SafeArea(
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              ListTile(title: Text('${e.name} · ${fmtDate(d)}', style: const TextStyle(fontWeight: FontWeight.w700))),
                              for (final o in ['present', 'late', 'absent', 'leave'])
                                ListTile(leading: CircleAvatar(radius: 8, backgroundColor: col(o)), title: Text({'present': t('حاضر', 'Present'), 'late': t('متأخر', 'Late'), 'absent': t('غائب', 'Absent'), 'leave': t('إجازة', 'Leave')}[o]!), onTap: () => Navigator.pop(c, o)),
                            ]),
                          ),
                        );
                        if (st != null) s.setAttendance(e.id, d, st);
                      },
                      child: Container(
                        height: 32,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: col(s.attendanceOf(e.id, d)).withValues(alpha: 0.15), borderRadius: BorderRadius.circular(8)),
                        child: Text(lab(s.attendanceOf(e.id, d)), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: col(s.attendanceOf(e.id, d)))),
                      ),
                    ),
                  ),
              ]),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      Text(t('غياب هذا الشهر يُخصم من الراتب (الراتب ÷ 30 لكل يوم).', 'Absences this month are deducted from pay (salary / 30 per day).'), style: TextStyle(fontSize: 12, color: mutedOf(context))),
      Text(month, style: const TextStyle(fontSize: 0)),
    ]);
  }

  Widget _payroll(BuildContext context, Store s) {
    final today = startOfDay(s.now());
    final month = Store.monthKey(today);
    final runs = [...s.payroll]..sort((a, b) => b.month.compareTo(a.month));
    final months = {...runs.map((r) => r.month)}.toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FilledButton.icon(
        onPressed: () {
          final made = s.runPayroll(month);
          toast(context, made.isEmpty ? t('الرواتب مُنشأة مسبقاً لهذا الشهر', 'Payroll already exists for this month') : t('تم احتساب رواتب $month', 'Payroll for $month created'));
        },
        icon: const Icon(Icons.calculate_outlined),
        label: Text(t('احتساب رواتب هذا الشهر ($month)', 'Run payroll for $month')),
      ),
      for (final m in months) ...[
        SectionTitle(m),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final r in runs.where((r) => r.month == m)) ...[
              ListTile(
                title: Text(s.employees.where((e) => e.id == r.employeeId).firstOrNull?.name ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(r.deduction > 0 ? t('خصم غياب ${money(r.deduction)}', 'Absence deduction ${money(r.deduction)}') : t('بدون خصم', 'No deductions')),
                trailing: r.paid
                    ? Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [Text(money(r.net), style: const TextStyle(fontWeight: FontWeight.w800)), Pill(t('مدفوع', 'Paid'))])
                    : FilledButton(onPressed: () => s.payPayroll(r.id), child: Text(t('دفع ${money(r.net)}', 'Pay ${money(r.net)}'))),
              ),
              const Divider(),
            ],
          ]),
        ),
      ],
    ]);
  }
}

Future<void> editEmployee(BuildContext context, Employee? existing) async {
  final s = storeOf(context);
  final name = TextEditingController(text: existing?.name ?? '');
  final role = TextEditingController(text: existing?.role ?? '');
  final phone = TextEditingController(text: existing?.phone ?? '');
  final salary = TextEditingController(text: existing == null ? '' : money(existing.salary).replaceAll(',', ''));
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sc) => Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(sc).bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(existing == null ? t('موظف جديد', 'New employee') : t('تعديل موظف', 'Edit employee'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        Field(t('الاسم', 'Name'), name, autofocus: true),
        Field(t('الوظيفة', 'Role'), role),
        Field(t('الهاتف', 'Phone'), phone, keyboard: TextInputType.phone),
        Field(t('الراتب الشهري', 'Monthly salary'), salary, keyboard: TextInputType.number),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty) return;
              final e = existing ?? Employee(id: s.newEmployeeId(), name: '');
              e
                ..name = name.text.trim()
                ..role = role.text.trim()
                ..phone = phone.text.trim()
                ..salary = parseMoney(salary.text) ?? 0;
              s.saveEmployee(e);
              Navigator.pop(sc);
            },
            child: Text(t('حفظ', 'Save')),
          ),
        ),
      ]),
    ),
  );
}
