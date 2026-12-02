import 'package:apprisal/data/memory_repository.dart';
import 'package:apprisal/data/store.dart';
import 'package:apprisal/models/evaluation.dart';
import 'package:apprisal/models/template.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

Future<Store> freshStore() async {
  final store = Store(MemoryRepository());
  await store.load();
  return store;
}

/// Fills every line the manager has to score, so sign-off is allowed.
void fillEverything(Evaluation e) {
  for (final line in e.template.allLines) {
    final entry = e.entry(line.key);
    if (line.kind == LineKind.score) {
      entry.manager = line.max;
      entry.self = line.max;
    } else if (line.kind == LineKind.percent) {
      entry.input = 100;
    } else if (line.kind == LineKind.bands) {
      entry.input = line.bands.map((b) => b.atLeast).reduce((a, b) => a > b ? a : b);
    } else {
      entry.flag = true;
    }
  }
}

void main() {
  test('one evaluation per rep per quarter: asking twice returns the same sheet', () async {
    final store = await freshStore();
    final emp = await store.addEmployee(name: 'محمد', region: 'القاهرة', department: 'المبيعات');
    final a = await store.ensureEvaluation(emp, 2026, 4);
    final b = await store.ensureEvaluation(emp, 2026, 4);
    expect(b.id, a.id);
    expect(store.data.evaluations.length, 1);
    final other = await store.ensureEvaluation(emp, 2027, 1);
    expect(other.id, isNot(a.id));
  });

  test('sign-off is refused while a line has no manager score', () async {
    final store = await freshStore();
    final emp = await store.addEmployee(name: 'سامي');
    final e = await store.ensureEvaluation(emp, 2026, 1);
    final err = await store.signOff(e, managerName: 'أحمد');
    expect(err, isNotNull);
    expect(err, contains('بند'));
    expect(e.isSigned, isFalse);
  });

  test('sign-off is refused without the manager name', () async {
    final store = await freshStore();
    final emp = await store.addEmployee(name: 'سامي');
    final e = await store.ensureEvaluation(emp, 2026, 1);
    fillEverything(e);
    final err = await store.signOff(e, managerName: '   ');
    expect(err, contains('اسم المدير'));
    expect(e.isSigned, isFalse);
  });

  test('a signed evaluation is locked and keeps its signer and date', () async {
    final store = await freshStore();
    final emp = await store.addEmployee(name: 'سامي');
    final e = await store.ensureEvaluation(emp, 2026, 1);
    fillEverything(e);
    final err = await store.signOff(e, managerName: 'أحمد', employeeSignature: 'سامي');
    expect(err, isNull);
    expect(e.isSigned, isTrue);
    expect(e.managerName, 'أحمد');
    expect(e.managerSignedAt, isNotNull);
    expect(e.employeeSignature, 'سامي');
    expect(e.employeeSignedAt, isNotNull);

    final save = await store.saveDraft(e);
    expect(save, isNotNull, reason: 'a signed sheet cannot be saved as a draft');
  });

  test('reopening is refused while the permission is off', () async {
    final store = await freshStore();
    final emp = await store.addEmployee(name: 'سامي');
    final e = await store.ensureEvaluation(emp, 2026, 1);
    fillEverything(e);
    await store.signOff(e, managerName: 'أحمد');
    final err = await store.reopen(e, pin: '1234');
    expect(err, contains('مقفولة'));
    expect(e.isSigned, isTrue);
  });

  test('reopening with the right PIN unlocks the sheet and leaves a trail', () async {
    final store = await freshStore();
    final settings = store.settings.copy()
      ..allowReopen = true
      ..reopenPinHash = pinHash('4321');
    await store.saveSettings(settings);
    final emp = await store.addEmployee(name: 'سامي');
    final e = await store.ensureEvaluation(emp, 2026, 1);
    fillEverything(e);
    await store.signOff(e, managerName: 'أحمد');

    final wrong = await store.reopen(e, pin: '0000', by: 'أحمد');
    expect(wrong, contains('غلط'));
    expect(e.isSigned, isTrue);

    final ok = await store.reopen(e, pin: '4321', by: 'أحمد');
    expect(ok, isNull);
    expect(e.isSigned, isFalse);
    expect(e.managerSignedAt, isNull);
    final trail = store.data.audit.where((a) => a.action == 'إعادة فتح تقييم').toList();
    expect(trail, isNotEmpty);
    expect(trail.last.by, 'أحمد');
  });

  test('a rep with an evaluation is deactivated, never removed', () async {
    final store = await freshStore();
    final emp = await store.addEmployee(name: 'سامي');
    await store.ensureEvaluation(emp, 2026, 1);
    await store.setEmployeeActive(emp, false);
    expect(store.employees.length, 1);
    expect(store.employees.single.active, isFalse);
    expect(store.data.evaluations.length, 1);
  });

  test('a later weight change never rewrites an evaluation already scored', () async {
    final store = await freshStore();
    final emp = await store.addEmployee(name: 'سامي');
    final e = await store.ensureEvaluation(emp, 2026, 1);
    fillEverything(e);
    final before = e.managerTotal;
    expect(before, 500);

    final changed = store.settings.copy();
    // Re-cut the sales target line to 50 instead of 100.
    final template = changed.template;
    final sales = template.sections.firstWhere((s) => s.key == 'sales');
    final newGroups = [
      for (final g in sales.groups)
        if (g.key == 'sales.target')
          ScoreGroup(key: g.key, label: g.label, lines: [g.lines.first.copyWith(max: 50)])
        else
          g,
    ];
    changed.template = ScoreTemplate(sections: [
      sales.copyWith(groups: newGroups),
      ...template.sections.where((s) => s.key != 'sales'),
    ]);
    await store.saveSettings(changed);

    expect(e.managerTotal, before, reason: 'the signed sheet keeps the template it was scored with');
    expect(store.settings.template.total, 450);
  });
}
