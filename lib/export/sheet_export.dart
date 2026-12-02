import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/sheets_ops.dart';
import '../data/store.dart';
import 'xlsx_writer.dart';

const List<String> kMonthNames = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', 'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

String _day(DateTime? d) {
  if (d == null) return '';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

String _n(num v) => v == v.roundToDouble() ? v.round().toString() : v.toString();

/// One sheet as plain rows: the same data feeds the Excel and the PDF.
class SheetTable {
  SheetTable({required this.name, required this.title, required this.headers, required this.rows, this.numeric = const {}, this.sumColumns = const []});

  /// Excel sheet name (31 characters at most).
  final String name;
  final String title;
  final List<String> headers;
  final List<List<String>> rows;

  /// Column numbers (0-based) written as numbers in Excel.
  final Set<int> numeric;

  /// Columns that also get a live SUM row under the table.
  final List<int> sumColumns;
}

SheetTable visitsTable(Store store, String repId, {int? year}) {
  final rows = <List<String>>[];
  for (final v in store.visitsOf(repId)) {
    if (year != null && v.date.year != year) continue;
    rows.add([
      _day(v.date),
      store.sheets.accountName(v.accountId),
      v.customer,
      v.speciality,
      v.timePlanned,
      v.productPlanned,
      v.objective,
      v.done == null ? '' : (v.done! ? 'YES' : 'NO'),
      v.notDoneReason,
      v.productDiscussed,
      v.agreed,
      _day(v.nextVisitDate),
      v.nextVisitNote,
    ]);
  }
  return SheetTable(
    name: 'الخطة والتقرير',
    title: 'الخطة الأسبوعية والتقرير اليومي',
    headers: const [
      'التاريخ', 'الحساب', 'العميل', 'التخصص', 'AM/PM', 'المنتج المخطط', 'الهدف', 'تمت؟', 'سبب عدم الإتمام',
      'المنتج المناقش', 'ما تم الاتفاق عليه', 'الزيارة القادمة', 'ملاحظة الزيارة القادمة',
    ],
    rows: rows,
  );
}

SheetTable coverageTable(Store store, String repId, int year) {
  final rows = <List<String>>[];
  for (final c in store.coverageOf(repId, year)) {
    final a = store.sheets.account(c.accountId);
    rows.add([
      a?.name ?? '',
      a?.area ?? '',
      a?.type ?? '',
      for (final m in c.months) '$m',
      '${c.total}',
    ]);
  }
  return SheetTable(
    name: 'التغطية',
    title: 'قائمة التغطية $year',
    headers: ['الحساب', 'المنطقة', 'نوع الحساب', ...kMonthNames, 'الإجمالي'],
    rows: rows,
    numeric: {for (var i = 3; i < 16; i++) i},
    sumColumns: [for (var i = 3; i < 15; i++) i],
  );
}

SheetTable funnelTable(Store store, String repId) {
  final rows = <List<String>>[];
  for (final o in store.opportunitiesOf(repId)) {
    rows.add([
      store.sheets.accountName(o.accountId),
      o.customer,
      o.speciality,
      o.mobile,
      o.items,
      o.offer ? 'Yes' : 'No',
      _day(o.offerDate),
      o.status,
      o.expectedMonth == 0 ? '' : kMonthNames[o.expectedMonth - 1],
      _n(o.expectedAmount),
      _n(o.actualAmount),
      _day(o.actualDate),
    ]);
  }
  return SheetTable(
    name: 'الفرص',
    title: 'قمع المبيعات',
    headers: const [
      'الحساب', 'العميل', 'التخصص', 'الموبايل', 'الأصناف', 'عرض رسمي', 'تاريخ العرض', 'الوضع الحالي', 'شهر الإقفال',
      'المتوقع (ج.م)', 'الفعلي (ج.م)', 'تاريخ الفعلي',
    ],
    rows: rows,
    numeric: const {9, 10},
    sumColumns: const [9, 10],
  );
}

/// The sheet as a real Excel file: header frozen, read from the right, numbers as
/// numbers, and the Total column and the sum row as live formulas.
Uint8List tableXlsx(SheetTable t) {
  final s = XSheet(t.name, widths: [for (var i = 0; i < t.headers.length; i++) i == 0 ? 28 : 16]);
  for (var c = 0; c < t.headers.length; c++) {
    s.put(c, 0, XCell.text(t.headers[c], style: 1));
  }
  final isCoverage = t.name == 'التغطية';
  for (var r = 0; r < t.rows.length; r++) {
    final row = t.rows[r];
    for (var c = 0; c < row.length; c++) {
      if (isCoverage && c == 15) {
        final at = r + 2;
        s.put(c, r + 1, XCell.formula('SUM(D$at:O$at)', num.tryParse(row[c]) ?? 0));
      } else if (t.numeric.contains(c)) {
        s.put(c, r + 1, XCell.number(num.tryParse(row[c]) ?? 0));
      } else {
        s.put(c, r + 1, XCell.text(row[c]));
      }
    }
  }
  if (t.sumColumns.isNotEmpty && t.rows.isNotEmpty) {
    final end = t.rows.length + 1;
    final sumRow = t.rows.length + 1;
    s.put(0, sumRow, const XCell.text('الإجمالي', style: 1));
    for (final c in [...t.sumColumns, if (isCoverage) 15]) {
      final col = XSheet.ref(c, 0).replaceAll(RegExp(r'\d+'), '');
      var total = 0.0;
      for (final row in t.rows) {
        total += num.tryParse(row[c]) ?? 0;
      }
      s.put(c, sumRow, XCell.formula('SUM(${col}2:$col$end)', total));
    }
  }
  return buildXlsx([s]);
}

/// The sheet as a landscape A4 PDF read from the right, with a header (name, period,
/// print date) and page numbers.
Future<Uint8List> tablePdf(SheetTable t, {required String repName, required String period, DateTime? printedAt}) async {
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
  final fb = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf'));
  final doc = pw.Document(
    title: '${t.title} - $repName',
    author: 'Apprisal',
    theme: pw.ThemeData.withFont(base: regular, bold: bold, fontFallback: [fb]),
  );
  const line = PdfColor.fromInt(0xFFCBD2D9);
  const soft = PdfColor.fromInt(0xFFDCEAF0);
  final cols = t.headers.length;
  final size = cols > 14 ? 6.5 : (cols > 10 ? 7.5 : 9.0);

  pw.Widget cell(String text, {bool strong = false, int flex = 1}) => pw.Expanded(
        flex: flex,
        child: pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 2),
          child: pw.Text(
            text,
            textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(text) ? pw.TextDirection.rtl : pw.TextDirection.ltr,
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(fontSize: size, fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal),
          ),
        ),
      );

  pw.Widget row(List<String> cells, {bool head = false}) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 3),
        decoration: pw.BoxDecoration(color: head ? soft : null, border: const pw.Border(bottom: pw.BorderSide(color: line, width: 0.5))),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [for (var i = 0; i < cells.length; i++) cell(cells[i], strong: head, flex: i == 0 ? 2 : 1)].reversed.toList(),
        ),
      );

  final printed = _day(printedAt ?? DateTime.now());
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: const pw.EdgeInsets.fromLTRB(24, 24, 24, 30),
    textDirection: pw.TextDirection.rtl,
    header: (ctx) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
      pw.Text(t.title, textDirection: pw.TextDirection.rtl, style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold)),
      pw.Text('المندوب: $repName', textDirection: pw.TextDirection.rtl, style: const pw.TextStyle(fontSize: 10)),
      pw.Text('الفترة: $period', textDirection: pw.TextDirection.rtl, style: const pw.TextStyle(fontSize: 10)),
      pw.SizedBox(height: 6),
    ]),
    footer: (ctx) => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
      pw.Text('صفحة ${ctx.pageNumber} / ${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      pw.Text('تاريخ الطباعة: $printed', textDirection: pw.TextDirection.rtl, style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
    ]),
    build: (ctx) => [
      row(t.headers, head: true),
      if (t.rows.isEmpty) pw.Padding(padding: const pw.EdgeInsets.all(12), child: pw.Text('لا توجد بيانات في هذه الفترة.', textDirection: pw.TextDirection.rtl)),
      for (final r in t.rows) row(r),
    ],
  ));
  return doc.save();
}
