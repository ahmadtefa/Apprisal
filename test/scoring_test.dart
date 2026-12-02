import 'package:apprisal/models/evaluation.dart';
import 'package:apprisal/models/template.dart';
import 'package:apprisal/scoring/scoring.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

ScoreLine lineOf(ScoreTemplate t, String key) {
  final line = t.line(key);
  expect(line, isNotNull, reason: 'line $key missing from the template');
  return line!;
}

void main() {
  final template = ScoreTemplate.standard();

  group('the paper form, as weights', () {
    test('every section adds up to the paper', () {
      final sales = template.sections.firstWhere((s) => s.key == 'sales');
      final core = template.sections.firstWhere((s) => s.key == 'core');
      final personal = template.sections.firstWhere((s) => s.key == 'personal');
      final functional = template.sections.firstWhere((s) => s.key == 'functional');
      expect(sales.max, 300);
      expect(core.max, 100);
      expect(personal.max, 31);
      expect(functional.max, 69);
      expect(template.total, 500, reason: 'the lines add to 500 even though the paper footer says 200');
    });

    test('the five sales lines keep the paper weights', () {
      expect(lineOf(template, 'sales.target.pct').max, 100);
      expect(lineOf(template, 'sales.customers.count').max, 50);
      expect(lineOf(template, 'sales.items.count').max, 50);
      expect(lineOf(template, 'sales.classA.flag').max, 50);
      expect(lineOf(template, 'sales.turnkey.flag').max, 50);
    });

    test('the personal section splits 20 as four fives and 11 as three threes and a two', () {
      final adapt = template.sections.firstWhere((s) => s.key == 'personal').groups.firstWhere((g) => g.key == 'personal.adapt');
      expect(adapt.lines.map((l) => l.max).toList(), [3, 3, 3, 2]);
      final discipline =
          template.sections.firstWhere((s) => s.key == 'personal').groups.firstWhere((g) => g.key == 'personal.discipline');
      expect(discipline.lines.map((l) => l.max).toList(), [5, 5, 5, 5]);
    });
  });

  group('measured lines are computed, never typed', () {
    test('achievement percent takes its share of 100 and stops at 100', () {
      final line = lineOf(template, 'sales.target.pct');
      expect(scoreForLine(line, input: 100), 100);
      expect(scoreForLine(line, input: 50), 50);
      expect(scoreForLine(line, input: 0), 0);
      expect(scoreForLine(line, input: 130), 100, reason: 'over target is still full marks');
      expect(scoreForLine(line, input: -5), 0);
    });

    test('customers: 4 is half, 6 is full, 3 is nothing', () {
      final line = lineOf(template, 'sales.customers.count');
      expect(scoreForLine(line, input: 0), 0);
      expect(scoreForLine(line, input: 3), 0);
      expect(scoreForLine(line, input: 4), 25);
      expect(scoreForLine(line, input: 5), 25);
      expect(scoreForLine(line, input: 6), 50);
      expect(scoreForLine(line, input: 40), 50);
    });

    test('items: 1 is 10, 2 to 4 is 25, 5 is full', () {
      final line = lineOf(template, 'sales.items.count');
      expect(scoreForLine(line, input: 0), 0);
      expect(scoreForLine(line, input: 1), 10);
      expect(scoreForLine(line, input: 2), 25);
      expect(scoreForLine(line, input: 4), 25);
      expect(scoreForLine(line, input: 5), 50);
    });

    test('a full-or-zero line is the full mark or nothing', () {
      final line = lineOf(template, 'sales.classA.flag');
      expect(scoreForLine(line, flag: true), 50);
      expect(scoreForLine(line, flag: false), 0);
      expect(scoreForLine(line), 0);
    });

    test('a typed score is held inside the line max', () {
      final line = lineOf(template, 'core.job.1');
      expect(scoreForLine(line, typed: 5), 5);
      expect(scoreForLine(line, typed: 9), 5, reason: 'a line of 5 cannot score 9');
      expect(scoreForLine(line, typed: -2), 0);
      expect(scoreForLine(line), 0);
    });
  });

  group('totals', () {
    test('an empty evaluation scores zero out of 500', () {
      final e = Evaluation(
        id: 'e1',
        employeeId: 'p1',
        employeeName: 'محمد',
        region: 'القاهرة',
        department: 'المبيعات',
        year: 2026,
        quarter: 4,
        template: template,
        createdAt: DateTime(2026, 12, 1),
        updatedAt: DateTime(2026, 12, 1),
      );
      expect(e.maxTotal, 500);
      expect(e.managerTotal, 0);
      expect(e.percent, 0);
      expect(e.missingLines, template.allLines.length);
    });

    test('the manager column is what counts, and the self column is kept beside it', () {
      final e = Evaluation(
        id: 'e2',
        employeeId: 'p1',
        employeeName: 'محمد',
        region: 'القاهرة',
        department: 'المبيعات',
        year: 2026,
        quarter: 4,
        template: template,
        createdAt: DateTime(2026, 12, 1),
        updatedAt: DateTime(2026, 12, 1),
      );
      final line = lineOf(template, 'core.job.1');
      e.entry(line.key)
        ..self = 5
        ..manager = 3;
      expect(e.selfTotal, 5);
      expect(e.managerTotal, 3);
      expect(e.percent, closeTo(0.6, 0.0001));
    });
  });
}
