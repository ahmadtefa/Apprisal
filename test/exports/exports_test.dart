@Tags(['exports'])
library;

import 'dart:io';

import 'package:apprisal/export/xlsx_export.dart';
import 'package:apprisal/models/evaluation.dart';
import 'package:apprisal/models/settings.dart';
import 'package:apprisal/models/template.dart';
import 'package:apprisal/pdf/evaluation_pdf.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

Evaluation sample(String name, int quarter, double f, {bool signed = true}) {
  final template = ScoreTemplate.standard();
  final e = Evaluation(
    id: 'x-$name',
    employeeId: 'p-$name',
    employeeName: name,
    region: 'القاهرة',
    department: 'المبيعات',
    year: 2026,
    quarter: quarter,
    template: template,
    createdAt: DateTime(2026, 3, 1),
    updatedAt: DateTime(2026, 3, 20),
  );
  var n = 0;
  for (final line in template.allLines) {
    n++;
    final entry = e.entry(line.key);
    switch (line.kind) {
      case LineKind.percent:
        entry.target = 2000000;
        entry.input = (2000000 * f).roundToDouble();
      case LineKind.bands:
        entry.input = f > 0.8 ? line.bands.last.atLeast : 4;
      case LineKind.toggle:
        entry.flag = f > 0.7;
      case LineKind.score:
        final v = ((line.max * f).round() + (n % 3 == 0 ? -1 : 0)).clamp(0, line.max);
        entry.manager = v;
        entry.self = (v + 1).clamp(0, line.max);
    }
  }
  if (signed) {
    e.status = 'signed';
    e.managerName = 'أحمد القليتى';
    e.managerSignedAt = DateTime(2026, 3, 25, 11, 30);
    e.employeeSignature = name;
    e.employeeSignedAt = DateTime(2026, 3, 26, 9, 10);
  }
  e.notes = 'أداء كويس فوق المتوسط، وفيه بنود تحتاج شغل بسيط.';
  return e;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final dir = Directory('build/exports')..createSync(recursive: true);

  test('the evaluation PDF is produced and opens', () async {
    final bytes = await buildEvaluationPdf(sample('محمد سعيد', 4, 0.86), AppSettings.defaults(), printedAt: DateTime(2026, 12, 2));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    File('${dir.path}/evaluation.pdf').writeAsBytesSync(bytes);
    final draft = await buildEvaluationPdf(sample('هشام فتحي', 4, 0.55, signed: false), AppSettings.defaults(), printedAt: DateTime(2026, 12, 2));
    File('${dir.path}/evaluation-draft.pdf').writeAsBytesSync(draft);
  });

  test('the evaluation and ranking Excel files are produced', () {
    final a = sample('محمد سعيد', 4, 0.86);
    final b = sample('سامي عبد الله', 4, 0.7);
    final c = sample('هشام فتحي', 4, 0.55, signed: false);
    final one = buildEvaluationXlsx(a, AppSettings.defaults());
    expect(String.fromCharCodes(one.take(2)), 'PK');
    File('${dir.path}/evaluation.xlsx').writeAsBytesSync(one);
    final rank = buildRankingXlsx([a, b, c], AppSettings.defaults());
    File('${dir.path}/ranking.xlsx').writeAsBytesSync(rank);
    File('${dir.path}/expected.txt').writeAsStringSync('${a.managerTotal} ${a.maxTotal} ${a.percent.toStringAsFixed(4)} ${a.rating(AppSettings.defaults().ratings)}\n');
  });
}
