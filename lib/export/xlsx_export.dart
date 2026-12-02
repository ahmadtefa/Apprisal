import 'dart:typed_data';

import '../models/evaluation.dart';
import '../models/settings.dart';
import '../pdf/evaluation_pdf.dart' show lineScore;
import 'xlsx_writer.dart';

String _ratingFormula(String p) => 'IF($p>=0.95,"ممتاز",IF($p>=0.85,"جيد",IF($p>=0.75,"متوسط","ضعيف")))';

String _ratingOf(num p) => p >= 0.95 ? 'ممتاز' : p >= 0.85 ? 'جيد' : p >= 0.75 ? 'متوسط' : 'ضعيف';

/// One evaluation as an Excel sheet read from the right: department, competency, line,
/// weight, score, and the totals as live formulas.
Uint8List buildEvaluationXlsx(Evaluation e, AppSettings settings) {
  final s = XSheet('تقييم', widths: [18, 28, 34, 10, 10, 16, 24]);
  const heads = ['القسم', 'الكفاءة', 'البند', 'الوزن', 'الدرجة'];
  for (var i = 0; i < heads.length; i++) {
    s.put(i, 0, XCell.text(heads[i], style: 1));
  }
  s.put(6, 0, const XCell.text('الملخص', style: 1));
  var r = 1;
  var sumScore = 0;
  var sumMax = 0;
  for (final section in e.template.sections) {
    for (final group in section.groups) {
      for (final l in group.lines) {
        final score = lineScore(l, e.lines[l.key]);
        s.put(0, r, XCell.text(section.label));
        s.put(1, r, XCell.text(group.label));
        s.put(2, r, XCell.text(l.label));
        s.put(3, r, XCell.number(l.max));
        s.put(4, r, XCell.number(score));
        sumScore += score;
        sumMax += l.max;
        r++;
      }
    }
  }
  final last = r < 2 ? 2 : r;
  final pct = sumMax == 0 ? 0.0 : sumScore / sumMax;
  s.put(5, 1, const XCell.text('مجموع الدرجات', style: 1));
  s.put(6, 1, XCell.formula('SUM(E2:E$last)', sumScore));
  s.put(5, 2, const XCell.text('مجموع الأوزان', style: 1));
  s.put(6, 2, XCell.formula('SUM(D2:D$last)', sumMax));
  s.put(5, 3, const XCell.text('النسبة', style: 1));
  s.put(6, 3, XCell.formula('IFERROR(G2/G3,0)', pct, style: 3));
  s.put(5, 4, const XCell.text('التقدير', style: 1));
  s.put(6, 4, XCell.formula(_ratingFormula('G4'), _ratingOf(pct), style: 0));
  s.put(5, 6, const XCell.text('المندوب', style: 1));
  s.put(6, 6, XCell.text(e.employeeName));
  s.put(5, 7, const XCell.text('الربع', style: 1));
  s.put(6, 7, XCell.text('${e.quarter} / ${e.year}'));
  s.put(5, 8, const XCell.text('الحالة', style: 1));
  s.put(6, 8, XCell.text(e.isSigned ? 'موقَّع' : 'مسودة'));
  return buildXlsx([s]);
}

/// Every rep's evaluation for one quarter, ranked by percentage, with live formulas.
Uint8List buildRankingXlsx(List<Evaluation> evaluations, AppSettings settings, {List<String> unrated = const []}) {
  final s = XSheet('ترتيب الربع', widths: [10, 26, 16, 16, 12, 12, 12]);
  const heads = ['الترتيب', 'المندوب', 'مجموع الدرجات', 'مجموع الأوزان', 'النسبة', 'التقدير', 'الحالة'];
  for (var i = 0; i < heads.length; i++) {
    s.put(i, 0, XCell.text(heads[i], style: 1));
  }
  final n = evaluations.length;
  final end = n < 1 ? 2 : n + 1;
  final pcts = [for (final e in evaluations) e.maxTotal == 0 ? 0.0 : e.managerTotal / e.maxTotal];
  for (var i = 0; i < n; i++) {
    final e = evaluations[i];
    final row = i + 2;
    final rank = 1 + pcts.where((p) => p > pcts[i]).length;
    s.put(0, i + 1, XCell.formula('RANK(E$row,\$E\$2:\$E\$$end)', rank));
    s.put(1, i + 1, XCell.text(e.employeeName));
    s.put(2, i + 1, XCell.number(e.managerTotal));
    s.put(3, i + 1, XCell.number(e.maxTotal));
    s.put(4, i + 1, XCell.formula('IFERROR(C$row/D$row,0)', pcts[i], style: 3));
    s.put(5, i + 1, XCell.formula(_ratingFormula('E$row'), _ratingOf(pcts[i]), style: 0));
    s.put(6, i + 1, XCell.text(e.isSigned ? 'موقَّع' : 'مسودة'));
  }
  for (var k = 0; k < unrated.length; k++) {
    final r = n + 1 + k;
    s.put(0, r, const XCell.text('-'));
    s.put(1, r, XCell.text(unrated[k]));
    s.put(5, r, const XCell.text('غير مقيّم'));
  }
  return buildXlsx([s]);
}
