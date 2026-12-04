import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/format.dart';
import '../widgets.dart';

/// Barcode scanning. The camera backend is added in a later phase; until then
/// this asks for the code by hand (hardware scanners also type into fields).
Future<String?> scanBarcode(BuildContext context) async {
  final cam = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const _CameraScan()));
  if (cam == '__manual__') {
    if (!context.mounted) return null;
    return _manual(context);
  }
  return (cam == null || cam.isEmpty) ? null : normalizeDigits(cam);
}

class _CameraScan extends StatefulWidget {
  const _CameraScan();
  @override
  State<_CameraScan> createState() => _CameraScanState();
}

class _CameraScanState extends State<_CameraScan> {
  bool done = false;
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('مسح الباركود', 'Scan barcode')),
        actions: [TextButton(onPressed: () => Navigator.pop(context, '__manual__'), child: Text(t('يدوي', 'Manual')))],
      ),
      body: MobileScanner(
        onDetect: (cap) {
          if (done) return;
          final v = cap.barcodes.map((b) => b.rawValue).whereType<String>().firstOrNull;
          if (v != null) {
            done = true;
            Navigator.pop(context, v);
          }
        },
        errorBuilder: (c, e) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(t('الكاميرا غير متاحة. أدخل الباركود يدوياً.', 'Camera unavailable. Enter the code by hand.'), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: () => Navigator.pop(context, '__manual__'), child: Text(t('إدخال يدوي', 'Enter manually'))),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<String?> _manual(BuildContext context) async {
  final c = TextEditingController();
  final r = await showDialog<String>(
    context: context,
    builder: (dc) => AlertDialog(
      title: Text(t('إدخال الباركود', 'Enter barcode')),
      content: Field(t('الباركود', 'Barcode'), c, keyboard: TextInputType.number, autofocus: true),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dc), child: Text(t('إلغاء', 'Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(dc, c.text.trim()), child: Text(t('بحث', 'Find'))),
      ],
    ),
  );
  return (r == null || r.isEmpty) ? null : normalizeDigits(r);
}
