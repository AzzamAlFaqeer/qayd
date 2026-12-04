import 'package:material_ui/material_ui.dart';
import '../core/format.dart';
import 'screens/home.dart';
import 'screens/cashier.dart';
import 'screens/sales.dart';
import 'screens/inventory.dart';
import 'screens/more.dart';
import 'screens/parties.dart';
import 'screens/purchases.dart';
import 'screens/treasury.dart';
import 'screens/expenses.dart';
import 'screens/hr.dart';
import 'screens/accounting.dart';
import 'screens/reports.dart';
import 'screens/insights_page.dart';
import 'screens/settings.dart';
import 'widgets.dart';

class Dest {
  final IconData icon;
  final IconData selected;
  final String label;
  final Widget Function(BuildContext) build;
  const Dest(this.icon, this.selected, this.label, this.build);
}

List<Dest> allDestinations() => [
      Dest(Icons.dashboard_outlined, Icons.dashboard, t('الرئيسية', 'Home'), (c) => const HomeScreen()),
      Dest(Icons.point_of_sale_outlined, Icons.point_of_sale, t('الكاشير', 'Cashier'), (c) => const CashierScreen()),
      Dest(Icons.receipt_long_outlined, Icons.receipt_long, t('المبيعات', 'Sales'), (c) => const SalesScreen()),
      Dest(Icons.inventory_2_outlined, Icons.inventory_2, t('المخزون', 'Inventory'), (c) => const InventoryScreen()),
      Dest(Icons.local_shipping_outlined, Icons.local_shipping, t('المشتريات', 'Purchases'), (c) => const PurchasesScreen()),
      Dest(Icons.groups_outlined, Icons.groups, t('العملاء والموردون', 'Customers & suppliers'), (c) => const PartiesScreen()),
      Dest(Icons.account_balance_wallet_outlined, Icons.account_balance_wallet, t('الخزينة', 'Treasury'), (c) => const TreasuryScreen()),
      Dest(Icons.payments_outlined, Icons.payments, t('المصروفات', 'Expenses'), (c) => const ExpensesScreen()),
      Dest(Icons.badge_outlined, Icons.badge, t('الموارد البشرية', 'HR'), (c) => const HrScreen()),
      Dest(Icons.menu_book_outlined, Icons.menu_book, t('الحسابات', 'Accounting'), (c) => const AccountingScreen()),
      Dest(Icons.bar_chart_outlined, Icons.bar_chart, t('التقارير', 'Reports'), (c) => const ReportsScreen()),
      Dest(Icons.auto_awesome_outlined, Icons.auto_awesome, t('رؤى الأعمال', 'Insights'), (c) => const InsightsPage()),
      Dest(Icons.settings_outlined, Icons.settings, t('الإعدادات', 'Settings'), (c) => const SettingsScreen()),
    ];

/// Opens a section by id from anywhere (used by insight cards, quick actions).
void openSection(BuildContext c, String id) {
  final map = {
    'home': 0, 'cashier': 1, 'sales': 2, 'inventory': 3, 'purchases': 4,
    'parties': 5, 'treasury': 6, 'expenses': 7, 'hr': 8, 'accounting': 9,
    'reports': 10, 'insights': 11, 'settings': 12,
  };
  final i = map[id];
  if (i == null) return;
  final d = allDestinations()[i];
  Navigator.of(c).push(MaterialPageRoute(builder: d.build));
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final dests = allDestinations();
    storeOf(context); // rebuild on language change
    if (isWide(context)) {
      return Scaffold(
        body: Row(children: [
          NavigationRail(
            extended: MediaQuery.sizeOf(context).width >= 1180,
            selectedIndex: index,
            onDestinationSelected: (i) => setState(() => index = i),
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(12)),
                  child: const Icon(Icons.menu_book, color: Colors.white, size: 22),
                ),
                if (MediaQuery.sizeOf(context).width >= 1180) ...[
                  const SizedBox(width: 10),
                  const Text('قيد', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 24),
                ],
              ]),
            ),
            destinations: [
              for (final d in dests)
                NavigationRailDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selected), label: Text(d.label)),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(child: KeyedSubtree(key: ValueKey(index), child: dests[index].build(context))),
        ]),
      );
    }
    // Phone: Home, Sales, Cashier (center), Inventory, More.
    const phoneMap = [0, 2, 1, 3, -1];
    final labels = [dests[0], dests[2], dests[1], dests[3]];
    final sel = phoneMap.indexOf(index);
    return Scaffold(
      body: index == -1 ? const MoreScreen() : KeyedSubtree(key: ValueKey(index), child: dests[index].build(context)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: sel < 0 ? 4 : sel,
        onDestinationSelected: (i) => setState(() => index = i == 4 ? -1 : phoneMap[i]),
        destinations: [
          NavigationDestination(icon: Icon(labels[0].icon), selectedIcon: Icon(labels[0].selected), label: labels[0].label),
          NavigationDestination(icon: Icon(labels[1].icon), selectedIcon: Icon(labels[1].selected), label: labels[1].label),
          NavigationDestination(
              icon: const Icon(Icons.point_of_sale_outlined), selectedIcon: const Icon(Icons.point_of_sale), label: labels[2].label),
          NavigationDestination(icon: Icon(labels[3].icon), selectedIcon: Icon(labels[3].selected), label: labels[3].label),
          NavigationDestination(icon: const Icon(Icons.apps_outlined), selectedIcon: const Icon(Icons.apps), label: t('المزيد', 'More')),
        ],
      ),
    );
  }
}
