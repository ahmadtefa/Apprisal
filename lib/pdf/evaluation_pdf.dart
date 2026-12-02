import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/evaluation.dart';
import '../models/settings.dart';
import '../models/template.dart';
import '../scoring/scoring.dart';

String _pct(num v) => '${v.toStringAsFixed(1)}%';

String _day(DateTime? at) {
  if (at == null) return '';
  String two(int v) => v.toString().padLeft(2, '0');
  return '${at.year}-${two(at.month)}-${two(at.day)}';
}

/// The score a line carries, computed the same way the screen does.
int lineScore(ScoreLine line, LineEntry? entry) => scoreForLine(
      line,
      typed: entry?.manager,
      input: entry?.input,
      target: entry?.target,
      flag: entry?.flag,
    );

/// What was measured on a line, for the PDF and the Excel, or '' for a typed score.
String lineDetail(ScoreLine line, LineEntry? entry) {
  switch (line.kind) {
    case LineKind.score:
      return '';
    case LineKind.percent:
      final input = entry?.input;
      final target = entry?.target;
      if (input == null) return '';
      String n(num v) => v == v.roundToDouble() ? v.round().toString() : v.toString();
      return target == null ? n(input) : '${n(input)} / ${n(target)}';
    case LineKind.bands:
      final input = entry?.input;
      if (input == null) return '';
      return input == input.roundToDouble() ? input.round().toString() : input.toString();
    case LineKind.toggle:
      final flag = entry?.flag;
      if (flag == null) return '';
      return flag ? 'نعم' : 'لا';
  }
}

/// The evaluation as an A4 page set: the paper form's layout, both signatures.
Future<Uint8List> buildEvaluationPdf(Evaluation e, AppSettings settings, {DateTime? printedAt}) async {
  // IBM Plex Sans Arabic carries the Latin letters, digits and signs (%, /, -) the
  // form uses; Noto Naskh is the fallback for anything Plex lacks.
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
  final fbRegular = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf'));
  final fbBold = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoNaskhArabic-Bold.ttf'));
  final doc = pw.Document(
    title: 'تقييم ${e.employeeName} ${e.quarterLabel}',
    author: 'Apprisal',
    theme: pw.ThemeData.withFont(base: regular, bold: bold, fontFallback: [fbRegular, fbBold]),
  );

  const line = PdfColor.fromInt(0xFFCBD2D9);
  const soft = PdfColor.fromInt(0xFFF1F4F7);
  const accent = PdfColor.fromInt(0xFF0E6E8A);

  pw.Widget cell(String text, {double? width, pw.TextAlign align = pw.TextAlign.center, bool strong = false, double size = 10}) {
    final t = pw.Text(
      text,
      textAlign: align,
      textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(text) ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      style: pw.TextStyle(fontSize: size, fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal),
    );
    return width == null ? pw.Expanded(child: t) : pw.SizedBox(width: width, child: t);
  }

  pw.Widget row(List<pw.Widget> cells, {PdfColor? fill}) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: pw.BoxDecoration(color: fill, border: const pw.Border(bottom: pw.BorderSide(color: line, width: 0.5))),
        child: pw.Row(children: cells.reversed.toList()),
      );

  pw.Widget labelled(String label, String value) => pw.Row(children: [
        pw.Text(label, textDirection: pw.TextDirection.rtl, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.Text(value, textDirection: pw.TextDirection.ltr, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
      ].reversed.toList());

  final rating = e.rating(settings.ratings);
  final body = <pw.Widget>[
    pw.Text('نموذج تقييم أداء المندوبين', style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: accent)),
    pw.SizedBox(height: 8),
    pw.Container(
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(color: soft, borderRadius: pw.BorderRadius.circular(4)),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text('اسم المندوب: ${e.employeeName}', style: const pw.TextStyle(fontSize: 11)),
        pw.Text('المنطقة: ${e.region.isEmpty ? '-' : e.region}    القسم: ${e.department.isEmpty ? '-' : e.department}', style: const pw.TextStyle(fontSize: 11)),
        pw.Text('الربع: ${e.quarter}    السنة: ${e.year}', style: const pw.TextStyle(fontSize: 11)),
      ]),
    ),
    pw.SizedBox(height: 10),
    row([
      cell('البند', strong: true, align: pw.TextAlign.right),
      cell('القصوى', width: 46, strong: true),
      cell('القياس', width: 62, strong: true),
      cell('المندوب', width: 46, strong: true),
      cell('المدير', width: 46, strong: true),
    ], fill: soft),
  ];

  for (final section in e.template.sections) {
    body.add(pw.SizedBox(height: 6));
    body.add(row([
      cell(section.label, strong: true, align: pw.TextAlign.right, size: 11),
      cell('${section.max}', width: 46, strong: true),
      cell(_pct(e.sectionPercent(section)), width: 62, strong: true),
      cell('${e.sectionSelf(section)}', width: 46, strong: true),
      cell('${e.sectionManager(section)}', width: 46, strong: true),
    ], fill: const PdfColor.fromInt(0xFFDCEAF0)));
    for (final group in section.groups) {
      final multi = section.groups.length > 1 || group.lines.length > 1;
      if (multi) {
        body.add(row([
          cell(group.label, strong: true, align: pw.TextAlign.right),
          cell('${group.max}', width: 46, strong: true),
          cell('', width: 62),
          cell('${e.groupSelf(group)}', width: 46, strong: true),
          cell('${e.groupManager(group)}', width: 46, strong: true),
        ], fill: soft));
      }
      for (final l in group.lines) {
        final en = e.lines[l.key];
        body.add(row([
          cell(multi ? '   ${l.label}' : l.label, align: pw.TextAlign.right),
          cell('${l.max}', width: 46),
          cell(lineDetail(l, en), width: 62),
          cell(l.kind == LineKind.score && en?.self != null ? '${en!.self}' : '', width: 46),
          cell('${lineScore(l, en)}', width: 46),
        ]));
      }
    }
  }

  body.add(pw.SizedBox(height: 10));
  body.add(pw.Container(
    padding: const pw.EdgeInsets.all(8),
    decoration: pw.BoxDecoration(border: pw.Border.all(color: accent, width: 1), borderRadius: pw.BorderRadius.circular(4)),
    child: pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
      labelled('الإجمالي: ', '${e.managerTotal} / ${e.maxTotal}'),
      labelled('النسبة: ', _pct(e.percent)),
      pw.Text('التقدير: ${rating.isEmpty ? '-' : rating}', style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
    ].reversed.toList()),
  ));
  body.add(pw.SizedBox(height: 4));
  body.add(pw.Text('ممتاز 95 فأكثر · جيد 85 إلى أقل من 95 · متوسط 75 إلى أقل من 85 · ضعيف أقل من 75', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)));

  if (e.notes.trim().isNotEmpty) {
    body.add(pw.SizedBox(height: 8));
    body.add(pw.Text('ملاحظات المدير: ${e.notes.trim()}', style: const pw.TextStyle(fontSize: 10)));
  }

  pw.Widget signature(String title, String name, DateTime? at) => pw.Expanded(
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(title, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 16),
          pw.Container(decoration: const pw.BoxDecoration(border: pw.Border(top: pw.BorderSide(color: line))), padding: const pw.EdgeInsets.only(top: 3), child: pw.Text(name.isEmpty ? ' ' : name, style: const pw.TextStyle(fontSize: 10))),
          pw.Text('التاريخ: ${_day(at)}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
        ]),
      );

  body.add(pw.SizedBox(height: 18));
  body.add(pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
    signature('توقيع الموظف', e.employeeSignature, e.employeeSignedAt),
    pw.SizedBox(width: 24),
    signature('توقيع المدير المباشر', e.managerName, e.managerSignedAt),
  ].reversed.toList()));
  if (!e.isSigned) {
    body.add(pw.SizedBox(height: 8));
    body.add(pw.Text('مسودة: لم يوقَّع التقييم بعد.', style: const pw.TextStyle(fontSize: 9, color: PdfColors.red700)));
  }

  final printed = _day(printedAt ?? DateTime.now());
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 36),
    textDirection: pw.TextDirection.rtl,
    footer: (ctx) => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
      pw.Text('تاريخ الطباعة: $printed', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
      pw.Text('صفحة ${ctx.pageNumber} / ${ctx.pagesCount}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
    ].reversed.toList()),
    build: (ctx) => body,
  ));
  return doc.save();
}
