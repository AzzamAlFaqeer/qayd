import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../../core/insights.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home.dart' show InsightCard;

class InsightsPage extends StatelessWidget {
  const InsightsPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final a = Analytics(s);
    final list = a.insights();
    final hist = a.dailySales(14);
    final fc = a.forecast(7);
    final fcTotal = fc.fold(0, (x, p) => x + p.value);
    final wd = a.weekdayAverage();
    final wdMax = wd.values.fold(1, (x, v) => v > x ? v : x);
    final aging = a.aging();
    return PageShell(
      title: t('رؤى الأعمال', 'Business insights'),
      subtitle: t('تحليلات تلقائية من بياناتك على جهازك', 'Automatic analysis computed on your device'),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        for (final i in list) Padding(padding: const EdgeInsets.only(bottom: 8), child: InsightCard(i)),
        SectionTitle(t('توقع مبيعات الأسبوع القادم', 'Next 7 days forecast')),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(money(fcTotal, symbol: true), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
              const Spacer(),
              Pill(t('تقدير', 'Estimate'), color: Palette.terracotta),
            ]),
            Text(t('متوسط نفس اليوم في آخر 8 أسابيع مع اتجاه حديث', 'Same-weekday average over 8 weeks, scaled by the recent trend'), style: TextStyle(fontSize: 12, color: mutedOf(context))),
            const SizedBox(height: 14),
            BarChart(points: hist, secondary: fc, height: 170, labelEvery: 2),
          ]),
        ),
        SectionTitle(t('المبيعات حسب أيام الأسبوع', 'Sales by weekday')),
        Panel(
          child: Column(children: [
            for (final d in [6, 7, 1, 2, 3, 4, 5])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  SizedBox(width: 70, child: Text(weekdayName(d))),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(value: (wd[d] ?? 0) / wdMax, minHeight: 10, backgroundColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.08)),
                    ),
                  ),
                  SizedBox(width: 80, child: Text(money(wd[d] ?? 0), textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
                ]),
              ),
          ]),
        ),
        if (aging.isNotEmpty) ...[
          SectionTitle(t('أعمار ديون العملاء', 'Customer debt aging')),
          Panel(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final b in aging.take(6)) ...[
                ListTile(
                  title: Text(s.party(b.customerId)?.name ?? ''),
                  subtitle: Text('0-30: ${money(b.d0)}  ·  31-60: ${money(b.d31)}  ·  61-90: ${money(b.d61)}  ·  90+: ${money(b.d90)}'),
                  trailing: Text(money(b.total), style: TextStyle(fontWeight: FontWeight.w800, color: (b.d61 + b.d90) > 0 ? Palette.bad : null)),
                ),
                const Divider(),
              ],
            ]),
          ),
        ],
      ]),
    );
  }
}
