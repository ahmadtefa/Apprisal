import 'dart:convert';
import 'dart:typed_data';

import 'package:apprisal/data/memory_repository.dart';
import 'package:apprisal/data/sheets_ops.dart';
import 'package:apprisal/data/store.dart';
import 'package:apprisal/exchange/exchange.dart';
import 'package:apprisal/models/sheets.dart';
import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Store> fresh() async {
  final s = Store(MemoryRepository());
  await s.load();
  return s;
}

/// A rep's device: one rep, two accounts, a few visits, coverage and one opportunity.
Future<(Store, String)> repDevice() async {
  final s = await fresh();
  final rep = await s.addEmployee(name: 'كريم محمد', region: 'صعيد مصر');
  final a = await s.addAccount('مستشفى دار الشفا', repId: rep.id);
  final b = await s.addAccount('مستشفى سوهاج الجامعي', repId: rep.id);
  for (var i = 0; i < 3; i++) {
    final v = Visit(
      id: 'v$i',
      repId: rep.id,
      date: DateTime(2026, 3, 2 + i),
      accountId: i == 0 ? a.id : b.id,
      customer: 'د. تجربة $i',
      objective: 'عمل ديمو',
      done: i == 2 ? false : true,
      notDoneReason: i == 2 ? 'إجازة' : '',
      agreed: 'سطر أول\nسطر ثاني',
      updatedAt: DateTime(2026, 3, 2),
    );
    expect(await s.saveVisit(v, isNew: true), isNull);
  }
  final c = await s.ensureCoverage(rep.id, 2026, a.id);
  c.months[2] = 4;
  await s.saveCoverage(c);
  await s.saveOpportunity(Opportunity(id: 'o1', repId: rep.id, accountId: a.id, items: 'Suction', offer: true, expectedAmount: 90000, expectedMonth: 7, updatedAt: DateTime(2026, 3, 2)), isNew: true);
  return (s, rep.id);
}

void main() {
  test('a rep file previews on the manager device and applies once', () async {
    final (rep, repId) = await repDevice();
    final bytes = buildExchangeFile(rep, rep.employee(repId)!);
    final manager = await fresh();

    final p = previewExchange(manager, bytes, fileName: 'a.xlsx');
    expect(p.fileError, isNull);
    expect(p.createRep, isTrue, reason: 'the manager has never heard of this rep');
    expect(p.visits.length, 3);
    expect(p.errors, isEmpty);
    expect(manager.sheets.visits, isEmpty, reason: 'a preview changes nothing');

    expect(await applyExchange(manager, p), isNull);
    expect(manager.visitsOf(repId).length, 3);
    expect(manager.opportunitiesOf(repId).single.expectedAmount, 90000);
    expect(manager.coverageOf(repId, 2026).single.total, 4);
    expect(manager.visitsOf(repId).first.agreed, 'سطر أول\nسطر ثاني');
    expect(manager.data.employees.length, 1);

    final again = previewExchange(manager, bytes, fileName: 'a.xlsx');
    expect(again.duplicate, isTrue);
    expect(await applyExchange(manager, again), isNotNull);
    expect(manager.visitsOf(repId).length, 3);
  });

  test('a newer file updates a visit; an older edit never overwrites a newer one', () async {
    final (rep, repId) = await repDevice();
    final manager = await fresh();
    await applyExchange(manager, previewExchange(manager, buildExchangeFile(rep, rep.employee(repId)!)));

    final v = rep.sheets.visits.first;
    v.agreed = 'تعديل جديد';
    final base = DateTime.now();
    v.updatedAt = base.add(const Duration(days: 1));
    final second = previewExchange(manager, buildExchangeFile(rep, rep.employee(repId)!));
    expect(second.updated, greaterThanOrEqualTo(1));
    expect(await applyExchange(manager, second), isNull);
    expect(manager.sheets.visits.firstWhere((x) => x.id == v.id).agreed, 'تعديل جديد');

    manager.sheets.visits.firstWhere((x) => x.id == v.id).updatedAt = base.add(const Duration(days: 3));
    manager.sheets.visits.firstWhere((x) => x.id == v.id).agreed = 'تعديل المدير';
    v.agreed = 'أقدم';
    v.updatedAt = base.add(const Duration(days: 2));
    final third = previewExchange(manager, buildExchangeFile(rep, rep.employee(repId)!));
    await applyExchange(manager, third);
    expect(manager.sheets.visits.firstWhere((x) => x.id == v.id).agreed, 'تعديل المدير');
  });

  test('a file edited by hand after export is refused whole', () async {
    final (rep, repId) = await repDevice();
    final bytes = buildExchangeFile(rep, rep.employee(repId)!);
    final zip = ZipDecoder().decodeBytes(bytes);
    final out = Archive();
    for (final f in zip.files) {
      var data = f.content as List<int>;
      if (f.name.startsWith('xl/worksheets/')) {
        data = utf8.encode(utf8.decode(data).replaceAll('د. تجربة 1', 'د. مغيّر'));
      }
      out.addFile(ArchiveFile(f.name, data.length, data));
    }
    final tampered = Uint8List.fromList(ZipEncoder().encode(out));
    final manager = await fresh();
    final p = previewExchange(manager, tampered);
    expect(p.fileError, contains('checksum'));
    expect(await applyExchange(manager, p), isNotNull);
    expect(manager.sheets.visits, isEmpty);
  });

  test('something that is not a workbook is refused with a clear message', () async {
    final manager = await fresh();
    final p = previewExchange(manager, Uint8List.fromList(utf8.encode('hello')));
    expect(p.fileError, isNotNull);
    expect(p.ok, isFalse);
  });

  test('a bad row is rejected with its place and the good rows still come in', () async {
    final (rep, repId) = await repDevice();
    final a = rep.sheets.accounts.first;
    rep.sheets.visits.add(Visit(id: 'bad1', repId: repId, date: DateTime(2026, 3, 9), accountId: a.id, done: false, updatedAt: DateTime(2026, 3, 9)));
    rep.sheets.visits.add(Visit(id: 'bad2', repId: repId, date: DateTime(2026, 3, 9), accountId: 'nope', updatedAt: DateTime(2026, 3, 9)));
    final manager = await fresh();
    final p = previewExchange(manager, buildExchangeFile(rep, rep.employee(repId)!));
    expect(p.fileError, isNull);
    expect(p.rejected, 2);
    expect(p.errors.map((e) => e.column), containsAll(['not_done_reason', 'account_id']));
    expect(p.errors.every((e) => e.sheet == 'Visits' && e.row >= 2), isTrue);
    expect(p.visits.length, 3);
    expect(importErrorsXlsx(p).length, greaterThan(100));
  });

  test('an account with a new id but the same name joins the existing one', () async {
    final (rep, repId) = await repDevice();
    final manager = await fresh();
    final existing = await manager.addAccount('مستشفي  دار الشفاء');
    final p = previewExchange(manager, buildExchangeFile(rep, rep.employee(repId)!));
    expect(p.accountMerge.values, contains(existing.id));
    await applyExchange(manager, p);
    final named = manager.sheets.accounts.where((x) => !x.deleted && x.name.contains('دار الشفا')).length;
    expect(named, 1);
    expect(manager.visitsOf(repId).where((v) => v.accountId == existing.id).length, 1);
  });

  test('the same id twice in one file keeps the last row', () async {
    final (rep, repId) = await repDevice();
    final a = rep.sheets.accounts.first;
    rep.sheets.visits.add(Visit(id: 'v0', repId: repId, date: DateTime(2026, 3, 2), accountId: a.id, agreed: 'الأخير', updatedAt: DateTime.now().add(const Duration(days: 9))));
    final manager = await fresh();
    final p = previewExchange(manager, buildExchangeFile(rep, rep.employee(repId)!));
    expect(p.visits.length, 3);
    expect(p.visits.firstWhere((v) => v.id == 'v0').agreed, 'الأخير');
  });
}
