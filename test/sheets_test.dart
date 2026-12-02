import 'package:apprisal/data/memory_repository.dart';
import 'package:apprisal/data/repository.dart';
import 'package:apprisal/data/sheets_ops.dart';
import 'package:apprisal/data/store.dart';
import 'package:apprisal/models/sheets.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Store> fresh() async {
  final s = Store(MemoryRepository());
  await s.load();
  return s;
}

void main() {
  test('the same hospital typed two ways is one account', () async {
    final s = await fresh();
    final a = await s.addAccount('مستشفى دار الشفاء', repId: 'r1');
    final b = await s.addAccount('مستشفي  دار الشفا', repId: 'r1');
    expect(b.id, a.id);
    expect(s.accountsOf('r1').length, 1);
  });

  test('a visit needs an account, and a missed visit needs a reason', () async {
    final s = await fresh();
    final a = await s.addAccount('مستشفى النزهة', repId: 'r1');
    final v = Visit(id: 'v1', repId: 'r1', date: DateTime(2026, 3, 2), updatedAt: DateTime(2026, 3, 2));
    expect(await s.saveVisit(v, isNew: true), isNotNull);
    v.accountId = a.id;
    v.done = false;
    expect(await s.saveVisit(v, isNew: true), isNotNull);
    v.notDoneReason = 'العميل في إجازة';
    expect(await s.saveVisit(v, isNew: true), isNull);
    expect(s.visitsOf('r1').length, 1);
    await s.deleteVisit(v);
    expect(s.visitsOf('r1'), isEmpty);
    expect(s.sheets.visits.length, 1, reason: 'a deleted visit is hidden, not removed');
  });

  test('coverage total is the sum of the twelve months and one row per account and year', () async {
    final s = await fresh();
    final a = await s.addAccount('مستشفى كليوباترا', repId: 'r1');
    final c = await s.ensureCoverage('r1', 2026, a.id);
    final again = await s.ensureCoverage('r1', 2026, a.id);
    expect(again.id, c.id);
    for (var i = 0; i < 12; i++) {
      c.months[i] = i < 10 ? 2 : 3;
    }
    expect(c.total, 26);
    expect(await s.saveCoverage(c), isNull);
    c.months[0] = 120;
    expect(await s.saveCoverage(c), isNotNull);
  });

  test('an opportunity refuses a negative amount and a month outside 1 to 12', () async {
    final s = await fresh();
    final a = await s.addAccount('مستشفى سان بيتر', repId: 'r1');
    final o = Opportunity(id: 'o1', repId: 'r1', accountId: a.id, updatedAt: DateTime(2026, 3, 2));
    o.expectedAmount = -5;
    expect(await s.saveOpportunity(o, isNew: true), isNotNull);
    o.expectedAmount = 150000;
    o.expectedMonth = 13;
    expect(await s.saveOpportunity(o, isNew: true), isNotNull);
    o.expectedMonth = 6;
    expect(await s.saveOpportunity(o, isNew: true), isNull);
    expect(s.opportunitiesOf('r1').single.expectedAmount, 150000);
  });

  test('sheets survive a backup and a merge: newer wins, the same file twice adds nothing', () async {
    final a = await fresh();
    final acc = await a.addAccount('مستشفى كوينز', repId: 'r1');
    final v = Visit(id: 'v1', repId: 'r1', date: DateTime(2026, 3, 2), accountId: acc.id, updatedAt: DateTime(2026, 3, 2));
    await a.saveVisit(v, isNew: true);

    final text = a.exportJson();
    final b = await fresh();
    final first = await b.importJson(text);
    expect(first.addedSheets, 2, reason: first.summary);
    expect(b.visitsOf('r1').length, 1);

    final second = await b.importJson(text);
    expect(second.addedSheets, 0);
    expect(b.visitsOf('r1').length, 1);

    final older = AppData.fromJson(a.data.toJson());
    older.sheets.visits.first.agreed = 'قديم';
    older.sheets.visits.first.updatedAt = DateTime(2020, 1, 1);
    mergeInto(b.data, older);
    expect(b.visitsOf('r1').first.agreed, isNot('قديم'));
  });

  test('a backup written before the sheets existed still loads', () {
    final d = AppData.fromJson({'employees': [], 'evaluations': []});
    expect(d.sheets.visits, isEmpty);
    expect(d.sheets.lookups.objectives.length, 30);
    expect(d.sheets.lookups.specialities.length, 15);
  });
}
