import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/backup.dart';
import '../../core/format.dart';
import '../../core/seed.dart';
import '../../core/store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'import_invoice.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = storeOf(context);
    final set = s.settings;
    Widget card(String title, IconData icon, List<Widget> kids) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Panel(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 10),
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
              ]),
              const SizedBox(height: 14),
              ...kids,
            ]),
          ),
        );
    final shop = TextEditingController(text: set.shopName);
    final rate = TextEditingController(text: set.secondaryRate.toString());
    final vat = TextEditingController(text: set.vatRate.toString());
    final footer = TextEditingController(text: set.invoiceFooter);
    return PageShell(
      title: t('الإعدادات', 'Settings'),
      maxWidth: 760,
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
        card(t('المتجر', 'Shop'), Icons.storefront_outlined, [
          Field(t('اسم المتجر', 'Shop name'), shop, onChanged: (v) => s.updateSettings((x) => x.shopName = v)),
          Field(t('تذييل الفاتورة', 'Invoice footer'), footer, onChanged: (v) => s.updateSettings((x) => x.invoiceFooter = v)),
        ]),
        card(t('اللغة والمظهر', 'Language and look'), Icons.palette_outlined, [
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: 'ar', label: Text('العربية')), ButtonSegment(value: 'en', label: Text('English'))],
            selected: {set.lang},
            onSelectionChanged: (v) => s.updateSettings((x) => x.lang = v.first),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'light', label: Text(t('فاتح', 'Light')), icon: const Icon(Icons.light_mode_outlined, size: 18)),
              ButtonSegment(value: 'dark', label: Text(t('ليلي', 'Dark')), icon: const Icon(Icons.dark_mode_outlined, size: 18)),
              ButtonSegment(value: 'system', label: Text(t('النظام', 'System')), icon: const Icon(Icons.phone_android, size: 18)),
            ],
            selected: {set.theme},
            onSelectionChanged: (v) => s.updateSettings((x) => x.theme = v.first),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('أرقام لاتينية (123)', 'Latin digits (123)')),
            subtitle: Text(t('أوقفه لعرض الأرقام العربية ١٢٣', 'Turn off to show Arabic-Indic digits')),
            value: set.latinDigits,
            onChanged: (v) => s.updateSettings((x) => x.latinDigits = v),
          ),
        ]),
        card(t('العملة', 'Currency'), Icons.currency_exchange, [
          DropdownButtonFormField<String>(
            initialValue: set.currency,
            decoration: InputDecoration(labelText: t('العملة الأساسية', 'Base currency')),
            items: [for (final c in supportedCurrencies) DropdownMenuItem(value: c, child: Text('$c  ${currencySymbol(c)}'))],
            onChanged: (v) => s.updateSettings((x) => x.currency = v!),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: set.secondaryCurrency,
                decoration: InputDecoration(labelText: t('عملة ثانوية', 'Secondary currency')),
                items: [for (final c in supportedCurrencies) DropdownMenuItem(value: c, child: Text(c))],
                onChanged: (v) => s.updateSettings((x) => x.secondaryCurrency = v!),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Field(t('سعر الصرف (1 = ؟)', 'Rate (1 = ?)'), rate, keyboard: TextInputType.number, onChanged: (v) => s.updateSettings((x) => x.secondaryRate = parseNum(v) ?? x.secondaryRate))),
          ]),
          Text(t('1 ${set.secondaryCurrency} = ${digits(set.secondaryRate.toString())} ${set.currency}', '1 ${set.secondaryCurrency} = ${set.secondaryRate} ${set.currency}'), style: TextStyle(color: mutedOf(context))),
        ]),
        card(t('الضريبة', 'VAT'), Icons.percent, [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('تفعيل الضريبة', 'Enable VAT')),
            subtitle: Text(t('تُضاف تلقائياً على فواتير البيع والشراء', 'Added to sales and purchase invoices')),
            value: set.vatEnabled,
            onChanged: (v) => s.updateSettings((x) => x.vatEnabled = v),
          ),
          if (set.vatEnabled) Field(t('نسبة الضريبة %', 'VAT rate %'), vat, keyboard: TextInputType.number, onChanged: (v) => s.updateSettings((x) => x.vatRate = parseNum(v) ?? x.vatRate)),
        ]),
        card(t('الأمان', 'Security'), Icons.lock_outline, [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t('طلب رمز PIN عند الفتح', 'Require PIN on open')),
            subtitle: Text(t('رمز من 4 أرقام يُحفظ على جهازك', '4-digit code stored on this device')),
            value: set.pin.isNotEmpty,
            onChanged: (v) async {
              if (!v) {
                s.updateSettings((x) => x.pin = '');
              } else {
                final pin = await _askPin(context);
                if (pin != null) s.updateSettings((x) => x.pin = pin);
              }
            },
          ),
        ]),
        card(t('الذكاء: استيراد فاتورة', 'Smart import'), Icons.document_scanner_outlined, [
          Text(t('ارفع صورة أو PDF أو الصق نص فاتورة المورد، ويقرأها التطبيق على جهازك بدون إنترنت.', 'Upload a photo or PDF, or paste a supplier invoice. It is read on your device, offline.'), style: TextStyle(color: mutedOf(context))),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ImportInvoiceScreen())),
            icon: const Icon(Icons.auto_awesome),
            label: Text(t('فتح الاستيراد الذكي', 'Open smart import')),
          ),
        ]),
        card(t('النسخ الاحتياطي', 'Backup'), Icons.cloud_sync_outlined, [
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: s.exportJson()));
              if (context.mounted) toast(context, t('نُسخت النسخة الاحتياطية (JSON) إلى الحافظة', 'Backup (JSON) copied to clipboard'));
            },
            icon: const Icon(Icons.download),
            label: Text(t('تصدير نسخة احتياطية', 'Export backup')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _importBackup(context, s),
            icon: const Icon(Icons.upload),
            label: Text(t('استيراد نسخة احتياطية', 'Import backup')),
          ),
          const SizedBox(height: 8),
          DriveBackupTile(store: s),
        ]),
        card(t('البيانات', 'Data'), Icons.storage_outlined, [
          OutlinedButton.icon(
            onPressed: () async {
              if (await confirm(context, t('تحميل بيانات تجريبية؟', 'Load demo data?'), body: t('سيتم استبدال البيانات الحالية.', 'This replaces your current data.'), danger: true)) {
                seedDemo(s);
                if (context.mounted) toast(context, t('تم تحميل البيانات التجريبية', 'Demo data loaded'));
              }
            },
            icon: const Icon(Icons.auto_fix_high),
            label: Text(t('تحميل بيانات تجريبية', 'Load demo data')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              if (await confirm(context, t('إعادة تهيئة النظام؟', 'Reset everything?'), body: t('حذف نهائي لكل البيانات.', 'Permanently deletes all data.'), yes: t('حذف', 'Delete'), danger: true)) {
                s.resetAll();
              }
            },
            icon: const Icon(Icons.restart_alt, color: Palette.bad),
            label: Text(t('إعادة تهيئة النظام', 'Reset system'), style: const TextStyle(color: Palette.bad)),
          ),
        ]),
        SectionTitle(t('سجل النشاطات', 'Activity log')),
        Panel(
          padding: EdgeInsets.zero,
          child: s.activity.isEmpty
              ? Padding(padding: const EdgeInsets.all(16), child: Text(t('لا نشاط', 'No activity')))
              : Column(children: [
                  for (final a in s.activity.take(40)) ...[
                    ListTile(
                      dense: true,
                      leading: Pill({'add': t('إضافة', 'Add'), 'edit': t('تعديل', 'Edit'), 'delete': t('حذف', 'Delete'), 'backup': t('نسخ', 'Backup'), 'import': t('استيراد', 'Import')}[a.action] ?? a.action,
                          color: a.action == 'delete' ? Palette.bad : Theme.of(context).colorScheme.primary),
                      title: Text(a.text),
                      subtitle: Text(fmtDateTime(a.at)),
                    ),
                    const Divider(),
                  ],
                ]),
        ),
        const SizedBox(height: 16),
        Center(child: Text(t('قيد · بيانات تجريبية فقط · MIT', 'Qayd · demo data only · MIT'), style: TextStyle(color: mutedOf(context), fontSize: 12))),
      ]),
    );
  }

  Future<String?> _askPin(BuildContext context) async {
    final c = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(t('اختر رمزاً من 4 أرقام', 'Choose a 4-digit PIN')),
        content: TextField(controller: c, keyboardType: TextInputType.number, maxLength: 4, obscureText: true, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: Text(t('إلغاء', 'Cancel'))),
          FilledButton(
            onPressed: () {
              final v = normalizeDigits(c.text);
              if (RegExp(r'^\d{4}$').hasMatch(v)) Navigator.pop(dc, v);
            },
            child: Text(t('حفظ', 'Save')),
          ),
        ],
      ),
    );
  }

  Future<void> _importBackup(BuildContext context, Store s) async {
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (dc) => AlertDialog(
        title: Text(t('استيراد نسخة احتياطية', 'Import backup')),
        content: SizedBox(width: 480, child: Field(t('الصق JSON هنا', 'Paste backup JSON here'), c, maxLines: 8)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dc), child: Text(t('إلغاء', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(dc, c.text), child: Text(t('استبدال البيانات', 'Replace data'))),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty) return;
    try {
      s.loadJson(text);
      s.touch();
      if (context.mounted) toast(context, t('تم استيراد البيانات', 'Backup restored'));
    } catch (e) {
      if (context.mounted) toast(context, t('ملف غير صالح', 'Invalid backup'), error: true);
    }
  }
}
