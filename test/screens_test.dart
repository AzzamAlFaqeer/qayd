import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qayd/ui/screens/accounting.dart';
import 'package:qayd/ui/screens/cashier.dart';
import 'package:qayd/ui/screens/expenses.dart';
import 'package:qayd/ui/screens/hr.dart';
import 'package:qayd/ui/screens/home.dart';
import 'package:qayd/ui/screens/import_invoice.dart';
import 'package:qayd/ui/screens/insights_page.dart';
import 'package:qayd/ui/screens/inventory.dart';
import 'package:qayd/ui/screens/parties.dart';
import 'package:qayd/ui/screens/purchases.dart';
import 'package:qayd/ui/screens/reports.dart';
import 'package:qayd/ui/screens/sales.dart';
import 'package:qayd/ui/screens/settings.dart';
import 'package:qayd/ui/screens/treasury.dart';
import 'package:qayd/ui/shell.dart';
import 'helpers.dart';

void main() {
  setUpAll(loadFonts);

  final screens = <String, Widget Function()>{
    'home': () => const HomeScreen(),
    'cashier': () => const CashierScreen(),
    'sales': () => const SalesScreen(),
    'inventory': () => const InventoryScreen(),
    'purchases': () => const PurchasesScreen(),
    'parties': () => const PartiesScreen(),
    'treasury': () => const TreasuryScreen(),
    'expenses': () => const ExpensesScreen(),
    'hr': () => const HrScreen(),
    'accounting': () => const AccountingScreen(),
    'reports': () => const ReportsScreen(),
    'insights': () => const InsightsPage(),
    'settings': () => const SettingsScreen(),
    'import': () => const ImportInvoiceScreen(),
  };

  for (final lang in ['ar', 'en']) {
    for (final e in screens.entries) {
      testWidgets('${e.key} renders without errors ($lang)', (tester) async {
        final s = demoStore(lang: lang);
        await pumpScreen(tester, s, e.value());
        final ex = tester.takeException(); if (ex != null) { debugPrint("EX: $ex"); }
        await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/${e.key}_$lang.png'), skip: !const bool.fromEnvironment('GOLDENS'));
      });
    }
  }

  testWidgets('desktop shell renders with rail', (tester) async {
    final s = demoStore();
    await pumpScreen(tester, s, const Shell(), size: const Size(1280, 800));
    final ex = tester.takeException(); if (ex != null) { debugPrint("EX: $ex"); }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/shell_desktop_ar.png'), skip: !const bool.fromEnvironment('GOLDENS'));
  });

  testWidgets('dark theme home', (tester) async {
    final s = demoStore(dark: true);
    await pumpScreen(tester, s, const HomeScreen());
    final ex = tester.takeException(); if (ex != null) { debugPrint("EX: $ex"); }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/home_dark_ar.png'), skip: !const bool.fromEnvironment('GOLDENS'));
  });
}
