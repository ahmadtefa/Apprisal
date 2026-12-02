import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../alerts/alerts.dart';
import '../i18n.dart';
import '../models/evaluation.dart';
import '../models/settings.dart';

/// The quarter's ranking as one A4 table: position, rep, score, percent, rating.
/// Reps with no evaluation come last as "not rated". [lang] picks the words and
/// the direction.
Future<Uint8List> buildRankingPdf(
  List<Evaluation> evaluations,
  AppSettings settings, {
  required int year,
  required int quarter,
  List<String> unrated = const [],
  Lang lang = Lang.ar,
  DateTime? printedAt,
}) async {
  final s = S(lang);
  final rtl = lang == Lang.ar;
  final regular = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'));
  final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
  final fbRegular = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoNaskhArabic-Regular.ttf'));
  final fbBold = pw.Font.ttf(await rootBundle.load('assets/fonts/NotoNaskhArabic-Bold.ttf'));
  final title = '${s.t('ranking.pdfTitle')} Q$quarter $year';
  final doc = pw.Document(
    title: title,
    author: 'Apprisal',
    theme: pw.ThemeData.withFont(base: regular, bold: bold, fontFallback: [fbRegular, fbBold]),
  );
  const line = PdfColor.fromInt(0xFFCBD2D9);
  const soft = PdfColor.fromInt(0xFFF1F4F7);
  const accent = PdfColor.fromInt(0xFF0E6E8A);

  pw.Widget cell(String text, {double? width, bool strong = false, pw.TextAlign align = pw.TextAlign.center}) {
    final t = pw.Text(
      text,
      textAlign: align,
      textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(text) ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      style: pw.TextStyle(fontSize: 11, fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal),
    );
    return width == null ? pw.Expanded(child: t) : pw.SizedBox(width: width, child: t);
  }

  pw.Widget row(List<pw.Widget> cells, {PdfColor? fill}) => pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        decoration: pw.BoxDecoration(color: fill, border: const pw.Border(bottom: pw.BorderSide(color: line, width: 0.5))),
        child: pw.Row(children: rtl ? cells.reversed.toList() : cells),
      );

  final ranks = competitionRanks([for (final e in evaluations) e.managerTotal]);
  final body = <pw.Widget>[
    pw.Text(title, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold, color: accent)),
    pw.SizedBox(height: 10),
    row([
      cell(s.t('ranking.col.rank'), width: 50, strong: true),
      cell(s.t('ranking.col.rep'), strong: true, align: rtl ? pw.TextAlign.right : pw.TextAlign.left),
      cell(s.t('ranking.col.score'), width: 80, strong: true),
      cell(s.t('ranking.col.percent'), width: 60, strong: true),
      cell(s.t('ranking.col.rating'), width: 70, strong: true),
    ], fill: soft),
    for (var i = 0; i < evaluations.length; i++)
      row([
        cell('${ranks[i]}', width: 50),
        cell(evaluations[i].employeeName, align: rtl ? pw.TextAlign.right : pw.TextAlign.left),
        cell('${evaluations[i].managerTotal} / ${evaluations[i].maxTotal}', width: 80),
        cell('${evaluations[i].percent.toStringAsFixed(1)}%', width: 60),
        cell(evaluations[i].rating(settings.ratings), width: 70),
      ]),
    for (final name in unrated)
      row([
        cell('-', width: 50),
        cell(name, align: rtl ? pw.TextAlign.right : pw.TextAlign.left),
        cell('', width: 80),
        cell('', width: 60),
        cell(s.t('ranking.unrated'), width: 70),
      ]),
  ];
  String two(int v) => v.toString().padLeft(2, '0');
  final at = printedAt ?? DateTime.now();
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 36),
    textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
    footer: (ctx) => pw.Text('${s.t('ranking.printed')}: ${at.year}-${two(at.month)}-${two(at.day)}', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
    build: (ctx) => body,
  ));
  return doc.save();
}
