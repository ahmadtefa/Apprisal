import 'package:apprisal/data/repository.dart';
import 'package:apprisal/models/employee.dart';
import 'package:apprisal/models/evaluation.dart';
import 'package:apprisal/models/settings.dart';
import 'package:apprisal/models/template.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

Employee emp(String id, String name, DateTime at) =>
    Employee(id: id, name: name, createdAt: at, updatedAt: at);

Evaluation ev(String id, String employeeId, {required DateTime at, String status = 'draft', int total = 0}) {
  final e = Evaluation(
    id: id,
    employeeId: employeeId,
    employeeName: 'مندوب',
    region: 'القاهرة',
    department: 'المبيعات',
    year: 2026,
    quarter: 1,
    template: ScoreTemplate.standard(),
    status: status,
    createdAt: at,
    updatedAt: at,
  );
  if (total > 0) {
    var left = total;
    for (final line in e.template.allLines) {
      if (left <= 0) break;
      if (line.kind != LineKind.score) continue;
      final v = left >= line.max ? line.max : left;
      e.entry(line.key).manager = v;
      left -= v;
    }
  }
  return e;
}

AppData dataWith({List<Employee> employees = const [], List<Evaluation> evaluations = const []}) => AppData(
      employees: List<Employee>.from(employees),
      evaluations: List<Evaluation>.from(evaluations),
      settings: AppSettings.defaults(),
      audit: [],
    );

void main() {
  final t0 = DateTime(2026, 1, 1, 10);
  final t1 = DateTime(2026, 2, 1, 10);
  final t2 = DateTime(2026, 3, 1, 10);

  test('an import adds what is new, updates what is newer, and leaves the rest', () {
    final target = dataWith(employees: [emp('a', 'قديم', t1)], evaluations: [ev('e1', 'a', at: t1, total: 200)]);
    final incoming = dataWith(
      employees: [emp('a', 'اسم محدث', t2), emp('b', 'جديد', t1)],
      evaluations: [ev('e1', 'a', at: t1, total: 100), ev('e2', 'b', at: t2, total: 150)],
    );

    final report = mergeInto(target, incoming);

    expect(report.addedEmployees, 1);
    expect(report.updatedEmployees, 1);
    expect(report.skippedEmployees, 0);
    expect(report.addedEvaluations, 1);
    expect(report.skippedEvaluations, 1, reason: 'the same age is not newer, so it is left alone');
    expect(report.updatedEvaluations, 0);
    expect(target.employees.firstWhere((e) => e.id == 'a').name, 'اسم محدث');
    expect(target.evaluations.length, 2);
    expect(target.evaluationById('e1')!.managerTotal, 200, reason: 'the incoming copy was not newer, so it was left alone');
  });

  test('a newer draft from another device does not overwrite a signed sheet here', () {
    final target = dataWith(evaluations: [ev('e1', 'a', at: t1, status: 'signed', total: 200)]);
    final incoming = dataWith(evaluations: [ev('e1', 'a', at: t2, status: 'draft', total: 100)]);

    final report = mergeInto(target, incoming);

    expect(report.skippedEvaluations, 1);
    expect(target.evaluationById('e1')!.isSigned, isTrue);
    expect(target.evaluationById('e1')!.managerTotal, 200);
  });

  test('the same file imported twice changes nothing the second time', () {
    final target = dataWith();
    final incoming = dataWith(employees: [emp('a', 'سامي', t1)], evaluations: [ev('e1', 'a', at: t1, total: 200)]);
    final first = mergeInto(target, incoming);
    expect(first.addedEmployees, 1);
    expect(first.addedEvaluations, 1);

    final second = mergeInto(target, incoming);
    expect(second.changed, isFalse);
    expect(second.skippedEmployees, 1);
    expect(second.skippedEvaluations, 1);
    expect(target.employees.length, 1);
    expect(target.evaluations.length, 1);
  });

  test('the report says what it did, in Arabic, with the counts', () {
    final target = dataWith();
    final incoming = dataWith(employees: [emp('a', 'سامي', t1)]);
    final report = mergeInto(target, incoming);
    expect(report.summary, contains('أُضيف 1'));
  });
}
