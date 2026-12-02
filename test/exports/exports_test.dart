@Tags(['exports'])
library;

import 'dart:io';

import 'package:apprisal/data/memory_repository.dart';
import 'package:apprisal/data/sheets_ops.dart';
import 'package:apprisal/data/store.dart';
import 'package:apprisal/export/sheet_export.dart';
import 'package:apprisal/export/xlsx_export.dart';
import 'package:apprisal/models/sheets.dart';
import 'package:apprisal/models/evaluation.dart';
import 'package:apprisal/models/settings.dart';
import 'package:apprisal/models/template.dart';
import 'package:apprisal/i18n.dart';
import 'package:apprisal/pdf/evaluation_pdf.dart';
import 'package:apprisal/pdf/ranking_pdf.dart';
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

  test('the ranking PDF is produced in Arabic and in English, with an unrated rep', () async {
    final list = [sample('محمد سعيد', 4, 0.86), sample('سامي عبد الله', 4, 0.7)];
    for (final lang in Lang.values) {
      final bytes = await buildRankingPdf(list, AppSettings.defaults(), year: 2026, quarter: 4, unrated: const ['هشام فتحي'], lang: lang, printedAt: DateTime(2026, 12, 2));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      File('${dir.path}/ranking-${lang.name}.pdf').writeAsBytesSync(bytes);
    }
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

  test('the three sheets export to PDF and Excel', () async {
    final store = Store(MemoryRepository());
    await store.load();
    final a = await store.addAccount('مستشفى دار الشفا', repId: 'r1');
    final b = await store.addAccount('مستشفى النزهة Intl', repId: 'r1');
    for (var i = 0; i < 30; i++) {
      final v = Visit(
        id: 'v$i',
        repId: 'r1',
        date: DateTime(2026, 3, 1 + i % 28),
        accountId: i.isEven ? a.id : b.id,
        customer: 'د. تجربة $i',
        speciality: 'ICU',
        timePlanned: i.isEven ? 'AM' : 'PM',
        objective: 'عمل ديمو',
        done: i % 7 == 0 ? false : true,
        notDoneReason: i % 7 == 0 ? 'العميل في إجازة' : '',
        agreed: 'سيتم عمل ديمو خلال يومين',
        updatedAt: DateTime(2026, 3, 1),
      );
      await store.saveVisit(v, isNew: true);
    }
    final c = await store.ensureCoverage('r1', 2026, a.id);
    for (var i = 0; i < 12; i++) {
      c.months[i] = 2 + i % 3;
    }
    await store.saveCoverage(c);
    final o = Opportunity(id: 'o1', repId: 'r1', accountId: a.id, items: 'Suction, Ventilator', offer: true, expectedAmount: 250000, expectedMonth: 6, updatedAt: DateTime(2026, 3, 1));
    await store.saveOpportunity(o, isNew: true);

    final visits = visitsTable(store, 'r1', year: 2026);
    final cov = coverageTable(store, 'r1', 2026);
    final funnel = funnelTable(store, 'r1');
    File('${dir.path}/visits.xlsx').writeAsBytesSync(tableXlsx(visits));
    File('${dir.path}/coverage.xlsx').writeAsBytesSync(tableXlsx(cov));
    File('${dir.path}/funnel.xlsx').writeAsBytesSync(tableXlsx(funnel));
    File('${dir.path}/visits.pdf').writeAsBytesSync(await tablePdf(visits, repName: 'مندوب تجربة', period: '2026', printedAt: DateTime(2026, 12, 2)));
    File('${dir.path}/coverage.pdf').writeAsBytesSync(await tablePdf(cov, repName: 'مندوب تجربة', period: '2026', printedAt: DateTime(2026, 12, 2)));
    expect(visits.rows.length, 30);
  });
}
