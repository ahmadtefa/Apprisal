import 'dart:typed_data';

import 'package:excel/excel.dart';

import '../models/evaluation.dart';
import '../models/settings.dart';
import '../pdf/evaluation_pdf.dart' show lineScore;

const String _sheetEval = 'تقييم';
const String _sheetRank = 'ترتيب الربع';

CellStyle _head() => CellStyle(bold: true, horizontalAlign: HorizontalAlign.Right, backgroundColorHex: ExcelColor.fromHexString('#DCEAF0'));
CellStyle _text() => CellStyle(horizontalAlign: HorizontalAlign.Right);
CellStyle _num() => CellStyle(horizontalAlign: HorizontalAlign.Left, numberFormat: NumFormat.standard_1);
CellStyle _pct() => CellStyle(horizontalAlign: HorizontalAlign.Left, numberFormat: NumFormat.custom(formatCode: '0.0%'));

const String _ratingFormula = '(IF({p}>=0.95,"ممتاز",IF({p}>=0.85,"جيد",IF({p}>=0.75,"متوسط","ضعيف"))))';

void _put(Sheet s, String at, CellValue v, CellStyle style) {
  final c = s.cell(CellIndex.indexByString(at));
  c.value = v;
  c.cellStyle = style;
}

/// One evaluation as an Excel sheet read from the right: department, competency, line,
/// weight, score, and the totals as live formulas.
Uint8List buildEvaluationXlsx(Evaluation e, AppSettings settings) {
  final book = Excel.createExcel();
  final defaultName = book.getDefaultSheet();
  final sheet = book[_sheetEval];
  if (defaultName != null && defaultName != _sheetEval) book.delete(defaultName);
  sheet.isRTL = true;

  const heads = ['القسم', 'الكفاءة', 'البند', 'الوزن', 'الدرجة'];
  for (var i = 0; i < heads.length; i++) {
    _put(sheet, '${String.fromCharCode(65 + i)}1', TextCellValue(heads[i]), _head());
  }
  _put(sheet, 'G1', TextCellValue('الملخص'), _head());
  var r = 2;
  for (final section in e.template.sections) {
    for (final group in section.groups) {
      for (final l in group.lines) {
        _put(sheet, 'A$r', TextCellValue(section.label), _text());
        _put(sheet, 'B$r', TextCellValue(group.label), _text());
        _put(sheet, 'C$r', TextCellValue(l.label), _text());
        _put(sheet, 'D$r', IntCellValue(l.max), _num());
        _put(sheet, 'E$r', IntCellValue(lineScore(l, e.lines[l.key])), _num());
        r++;
      }
    }
  }
  final last = r - 1 < 2 ? 2 : r - 1;
  _put(sheet, 'F2', TextCellValue('مجموع الدرجات'), _head());
  _put(sheet, 'G2', FormulaCellValue('SUM(E2:E$last)'), _num());
  _put(sheet, 'F3', TextCellValue('مجموع الأوزان'), _head());
  _put(sheet, 'G3', FormulaCellValue('SUM(D2:D$last)'), _num());
  _put(sheet, 'F4', TextCellValue('النسبة'), _head());
  _put(sheet, 'G4', FormulaCellValue('IFERROR(G2/G3,0)'), _pct());
  _put(sheet, 'F5', TextCellValue('التقدير'), _head());
  _put(sheet, 'G5', FormulaCellValue(_ratingFormula.replaceAll('{p}', 'G4')), _text());
  _put(sheet, 'F7', TextCellValue('المندوب'), _head());
  _put(sheet, 'G7', TextCellValue(e.employeeName), _text());
  _put(sheet, 'F8', TextCellValue('الربع'), _head());
  _put(sheet, 'G8', TextCellValue('${e.quarter} / ${e.year}'), _text());
  _put(sheet, 'F9', TextCellValue('الحالة'), _head());
  _put(sheet, 'G9', TextCellValue(e.isSigned ? 'موقَّع' : 'مسودة'), _text());
  sheet.setColumnWidth(0, 18);
  sheet.setColumnWidth(1, 28);
  sheet.setColumnWidth(2, 34);
  sheet.setColumnWidth(5, 16);
  sheet.setColumnWidth(6, 24);

  final bytes = book.encode();
  if (bytes == null) throw StateError('تعذر إنشاء ملف Excel.');
  return Uint8List.fromList(bytes);
}

/// Every rep's evaluation for one quarter, ranked by percentage, with live formulas.
Uint8List buildRankingXlsx(List<Evaluation> evaluations, AppSettings settings) {
  final book = Excel.createExcel();
  final defaultName = book.getDefaultSheet();
  final sheet = book[_sheetRank];
  if (defaultName != null && defaultName != _sheetRank) book.delete(defaultName);
  sheet.isRTL = true;
  final heads = ['الترتيب', 'المندوب', 'مجموع الدرجات', 'مجموع الأوزان', 'النسبة', 'التقدير', 'الحالة'];
  for (var i = 0; i < heads.length; i++) {
    _put(sheet, '${String.fromCharCode(65 + i)}1', TextCellValue(heads[i]), _head());
  }
  final n = evaluations.length;
  final end = n < 1 ? 2 : n + 1;
  for (var i = 0; i < n; i++) {
    final e = evaluations[i];
    final row = i + 2;
    _put(sheet, 'A$row', FormulaCellValue('RANK(E$row,\$E\$2:\$E\$$end)'), _num());
    _put(sheet, 'B$row', TextCellValue(e.employeeName), _text());
    _put(sheet, 'C$row', IntCellValue(e.managerTotal), _num());
    _put(sheet, 'D$row', IntCellValue(e.maxTotal), _num());
    _put(sheet, 'E$row', FormulaCellValue('IFERROR(C$row/D$row,0)'), _pct());
    _put(sheet, 'F$row', FormulaCellValue(_ratingFormula.replaceAll('{p}', 'E$row')), _text());
    _put(sheet, 'G$row', TextCellValue(e.isSigned ? 'موقَّع' : 'مسودة'), _text());
  }
  sheet.setColumnWidth(1, 26);
  for (final c in [2, 3, 4, 5, 6]) {
    sheet.setColumnWidth(c, 16);
  }
  final bytes = book.encode();
  if (bytes == null) throw StateError('تعذر إنشاء ملف Excel.');
  return Uint8List.fromList(bytes);
}
