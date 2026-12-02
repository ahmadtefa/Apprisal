import 'dart:typed_data';

import 'package:apprisal/data/memory_repository.dart';
import 'package:apprisal/data/sheets_ops.dart';
import 'package:apprisal/data/store.dart';
import 'package:apprisal/exchange/exchange.dart';
import 'package:apprisal/exchange/legacy_import.dart';
import 'package:apprisal/export/xlsx_writer.dart';
import 'package:flutter_test/flutter_test.dart';

void put(XSheet s, int col, int row, Object v) {
  s.put(col, row, v is num ? XCell.number(v.toDouble()) : XCell.text('$v'));
}

/// Synthetic workbook laid out like the rep's three originals. No real data.
List<int> workbook({String title = 'Sales Funnel 2026'}) {
  final f = XSheet('SALES FUNNEL 2023');
  put(f, 3, 2, title);
  put(f, 2, 8, 'Account');
  put(f, 4, 8, 'Items');
  // example row the template ships with
  put(f, 2, 9, 'اكتب هنا اسم الحساب');
  put(f, 11, 9, 1500000);
  // real rows
  put(f, 2, 10, '  مستشفى   النور ');
  put(f, 3, 10, 'القاهرة');
  put(f, 4, 10, 'Suction');
  put(f, 5, 10, 'Yes');
  put(f, 6, 10, 46000);
  put(f, 7, 10, 'د. سمير');
  put(f, 13, 10, 200000);
  put(f, 14, 10, 100000);
  put(f, 2, 11, 'مستشفى الأمل');
  put(f, 11, 11, 'abc');

  final r = XSheet('Report & plan ');
  put(r, 4, 12, 'Day');
  put(r, 5, 12, 'Date');
  put(r, 6, 12, 'ACCOUNT');
  put(r, 12, 12, 'Visit done or not');
  put(r, 5, 13, 'x');
  put(r, 6, 13, 'اكتب هنا اسم الحساب');
  put(r, 4, 14, 'Saturday');
  put(r, 5, 14, 46023);
  put(r, 6, 14, 'مستشفي النور');
  put(r, 7, 14, 'د. سمير');
  put(r, 11, 14, 'عمل ديمو');
  put(r, 12, 14, 'YES ');
  put(r, 5, 15, '03/01/2026');
  put(r, 6, 15, 'مستشفى سلام');
  put(r, 12, 15, 'NO');
  put(r, 5, 16, 'بكرة');
  put(r, 6, 16, 'مستشفى سلام');
  // same visit typed twice: one record
  put(r, 5, 17, 46023);
  put(r, 6, 17, 'مستشفى النور');
  put(r, 7, 17, 'د. سمير');
  put(r, 12, 17, 'YES');
  put(r, 14, 17, 'آخر نسخة');

  final c = XSheet('2023 coverage list ');
  put(c, 10, 1, 'Coverage List 2026');
  put(c, 6, 7, 'Account Name ');
  put(c, 10, 7, 'jan');
  put(c, 6, 8, 'مستشفى النور');
  put(c, 7, 8, 'القاهرة');
  put(c, 10, 8, 2);
  put(c, 18, 8, 3); // Sep
  put(c, 19, 8, 5); // the column after Sep is Nov
  put(c, 20, 8, 1); // Dec
  put(c, 6, 9, 'مستشفى سلام');
  put(c, 10, 9, 1.5);
  return buildXlsx([f, r, c]);
}

void main() {
  test('the rep\'s three original sheets import with the right months, skipping the template rows', () async {
    final s = Store(MemoryRepository());
    await s.load();
    final rep = await s.addEmployee(name: 'كريم');
    final p = previewLegacyWorkbook(s, Uint8List.fromList(workbook()), rep);
    expect(p.fileError, isNull);

    expect(p.opportunities.length, 1);
    final o = p.opportunities.single;
    expect(o.expectedAmount, 300000);
    expect(o.expectedMonth, 3);
    expect(o.offer, isTrue);

    expect(p.visits.length, 2, reason: 'template row skipped, duplicate merged, bad date rejected');
    final done = p.visits.firstWhere((v) => v.done == true);
    expect(done.date, DateTime(2026, 1, 1));
    expect(done.agreed, 'آخر نسخة', reason: 'last row wins');
    final missed = p.visits.firstWhere((v) => v.done == false);
    expect(missed.date, DateTime(2026, 1, 3));
    expect(missed.notDoneReason, isNotEmpty);

    expect(p.coverage.length, 1, reason: 'the 1.5 visits row is rejected');
    final cov = p.coverage.single;
    expect(cov.year, 2026);
    expect(cov.months[8], 3);
    expect(cov.months[9], 0, reason: 'October has no column in the original');
    expect(cov.months[10], 5);
    expect(cov.months[11], 1);

    final bad = p.errors.map((e) => '${e.sheet.trim()}:${e.column}').toSet();
    expect(bad, containsAll(['SALES FUNNEL 2023:month 1', 'Report & plan:Date', '2023 coverage list:month 1']));
    expect(s.sheets.visits, isEmpty, reason: 'a preview changes nothing');
  });

  test('applying twice, or applying a changed copy, adds nothing new and keeps in-app edits', () async {
    final s = Store(MemoryRepository());
    await s.load();
    final rep = await s.addEmployee(name: 'كريم');
    final bytes = Uint8List.fromList(workbook());
    expect(await applyExchange(s, previewLegacyWorkbook(s, bytes, rep)), isNull);
    final visits = s.sheets.visits.length;
    final accounts = s.sheets.accounts.length;
    expect(accounts, 2, reason: 'the same name typed two ways is one account');

    final again = previewLegacyWorkbook(s, bytes, rep);
    expect(again.duplicate, isTrue);
    expect(await applyExchange(s, again), isNotNull);

    final v = s.sheets.visits.first;
    v.agreed = 'عدّلته من التطبيق';
    v.updatedAt = DateTime.now();
    final p2 = previewLegacyWorkbook(s, Uint8List.fromList(workbook(title: 'Sales Funnel 2026 v2')), rep);
    expect(p2.added, 0, reason: 'nothing new in the second copy');
    await applyExchange(s, p2);
    expect(s.sheets.visits.length, visits);
    expect(s.sheets.visits.first.agreed, 'عدّلته من التطبيق');
  });

  test('dates and numbers as people type them', () {
    expect(parseLegacyDate('46023'), DateTime(2026, 1, 1));
    expect(parseLegacyDate('22/09/2026'), DateTime(2026, 9, 22));
    expect(parseLegacyDate('15-10-2026'), DateTime(2026, 10, 15));
    expect(parseLegacyDate('2026-11-15 00:00:00'), DateTime(2026, 11, 15));
    expect(parseLegacyDate('31/02/2026'), isNull);
    expect(parseLegacyDate('بكرة'), isNull);
    expect(parseLegacyNumber('10%'), 10);
    expect(parseLegacyNumber('1,500'), 1500);
    expect(parseLegacyNumber('١٢٣'), 123);
    expect(parseLegacyNumber('abc'), isNull);
    expect(parseLegacyNumber(''), 0);
  });

  test('a workbook without any of the three sheets is refused', () async {
    final s = Store(MemoryRepository());
    await s.load();
    final rep = await s.addEmployee(name: 'كريم');
    final other = XSheet('Sheet1');
    put(other, 0, 0, 'x');
    final p = previewLegacyWorkbook(s, Uint8List.fromList(buildXlsx([other])), rep);
    expect(p.ok, isFalse);
  });
}
