import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../shell.dart';
import '../widgets.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final dests = allDestinations();
    // Phone tabs already cover Home, Cashier, Sales, Inventory.
    final items = [4, 5, 6, 7, 8, 9, 10, 11, 12];
    return PageShell(
      title: t('المزيد', 'More'),
      subtitle: storeOf(context).settings.shopName,
      child: ListView(padding: const EdgeInsets.all(16), children: [
        TileGrid(minWidth: 150, children: [
          for (final i in items)
            Panel(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: dests[i].build)),
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
              child: Column(children: [
                Icon(dests[i].icon, size: 28, color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 10),
                Text(dests[i].label, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w600)),
              ]),
            ),
        ]),
      ]),
    );
  }
}
