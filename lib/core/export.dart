import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:material_ui/material_ui.dart';
import 'format.dart';
import 'models.dart';
import 'store.dart';
import '../ui/widgets.dart';

String _csv(String v) => '"${v.replaceAll('"', '""')}"';

String salesCsv(List<Invoice> list) {
  final b = StringBuffer('number,date,customer,method,subtotal,discount,tax,total,paid\n');
  for (final i in list) {
    b.writeln([
      i.number, fmtDate(i.date), _csv(i.partyName), i.method,
      (i.subtotal / 100).toStringAsFixed(2), (i.discount / 100).toStringAsFixed(2),
      (i.tax / 100).toStringAsFixed(2), (i.total / 100).toStringAsFixed(2), (i.paid / 100).toStringAsFixed(2),
    ].join(','));
  }
  return b.toString();
}

String trialBalanceCsv(Store s) {
  final b = StringBuffer('code,account,debit,credit\n');
  for (final r in s.trialBalance()) {
    b.writeln('${r.account.code},${_csv(r.account.nameEn)},${(r.debit / 100).toStringAsFixed(2)},${(r.credit / 100).toStringAsFixed(2)}');
  }
  return b.toString();
}

/// Copies text to the clipboard. File sharing is added with the PDF phase.
Future<void> exportText(BuildContext context, String name, String text) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    toast(context, t('نُسخ $name إلى الحافظة', '$name copied to clipboard'));
  }
}

Future<void> shareInvoicePdf(BuildContext context, Store s, Invoice inv) async {
  try {
    final bytes = await buildInvoicePdf(s, inv);
    await Printing.sharePdf(bytes: bytes, filename: '${inv.number}.pdf');
  } catch (e) {
    if (context.mounted) toast(context, t('تعذر إنشاء PDF', 'Could not create PDF'));
  }
}

Future<Uint8List> buildInvoicePdf(Store s, Invoice inv) async {
  final reg = pw.Font.ttf(await rootBundle.load('assets/fonts/Tajawal-Light.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/Tajawal-Bold.ttf'));
  final rtl = Fmt.lang == 'ar';
  final doc = pw.Document();
  pw.Widget cell(String x, {bool b = false, pw.Alignment al = pw.Alignment.centerLeft}) =>
      pw.Container(alignment: al, padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 6), child: pw.Text(x, style: pw.TextStyle(font: b ? bold : reg, fontSize: 11)));
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a5,
    theme: pw.ThemeData.withFont(base: reg, bold: bold),
    textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
    build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Text(s.settings.shopName, style: pw.TextStyle(font: bold, fontSize: 18)),
      pw.SizedBox(height: 4),
      pw.Text('${inv.number}  -  ${fmtDate(inv.date)}'),
      pw.Text('${t('العميل', 'Customer')}: ${inv.partyName}'),
      pw.SizedBox(height: 10),
      pw.Table(border: pw.TableBorder.all(color: PdfColors.grey400), children: [
        pw.TableRow(decoration: const pw.BoxDecoration(color: PdfColors.grey200), children: [
          cell(t('الصنف', 'Item'), b: true), cell(t('الكمية', 'Qty'), b: true), cell(t('السعر', 'Price'), b: true), cell(t('المجموع', 'Total'), b: true),
        ]),
        for (final l in inv.lines)
          pw.TableRow(children: [cell(l.name), cell(qty(l.qty)), cell(money(l.unitPrice)), cell(money(l.total))]),
      ]),
      pw.SizedBox(height: 10),
      pw.Text('${t('المجموع الفرعي', 'Subtotal')}: ${money(inv.subtotal)}'),
      if (inv.discount > 0) pw.Text('${t('الخصم', 'Discount')}: ${money(inv.discount)}'),
      if (inv.tax > 0) pw.Text('${t('الضريبة', 'VAT')}: ${money(inv.tax)}'),
      pw.Text('${t('الإجمالي', 'Total')}: ${money(inv.total, symbol: true)}', style: pw.TextStyle(font: bold, fontSize: 14)),
    ]),
  ));
  return doc.save();
}
