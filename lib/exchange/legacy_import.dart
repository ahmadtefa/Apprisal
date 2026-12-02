import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../data/sheets_ops.dart';
import '../data/store.dart';
import '../export/xlsx_reader.dart';
import '../models/employee.dart';
import '../models/sheets.dart';
import 'exchange.dart';

/// Reads the rep's own workbooks (Sales Funnel, Report & plan, Coverage list) and
/// returns the same preview an exchange file gives, so the manager sees counts and
/// errors before anything changes and [applyExchange] does the writing.
/// Everything lands under [rep]. Records get ids derived from their content, so
/// importing the same file twice changes nothing.
ExchangePreview previewLegacyWorkbook(Store store, Uint8List bytes, Employee rep, {String fileName = ''}) {
  final p = ExchangePreview()
    ..fileName = fileName
    ..repMatch = rep
    ..repName = rep.name
    ..sourceRepId = rep.id
    ..checksum = sha256.convert(bytes).toString();
  XBook book;
  try {
    book = readXlsx(bytes);
  } on FormatException catch (e) {
    p.fileError = e.message;
    return p;
  }
  for (final i in store.sheets.imports) {
    if (i['checksum'] == p.checksum) p.duplicate = true;
  }
  final names = {for (final a in store.sheets.accounts) if (!a.deleted) normalizeName(a.name): a.id};
  final fileAccounts = <String, Account>{};
  // Old on purpose: a re-import never overwrites what was edited in the app since.
  final stamp = DateTime(2000);

  String accountId(String raw, {String area = '', String type = ''}) {
    final name = cleanText(raw);
    final key = normalizeName(name);
    final known = names[key];
    if (known != null) return known;
    final existing = fileAccounts[key];
    if (existing != null) {
      if (existing.area.isEmpty) existing.area = area;
      if (existing.type.isEmpty) existing.type = type;
      return existing.id;
    }
    final a = Account(id: 'L${_hash('acc|${rep.id}|$key')}', name: name, area: area, type: type, updatedAt: stamp);
    fileAccounts[key] = a;
    return a.id;
  }

  var found = 0;
  for (final entry in book.sheets.entries) {
    final lower = entry.key.toLowerCase();
    if (lower.contains('sales funnel')) {
      found++;
      _funnel(p, entry.key, entry.value, rep, accountId, stamp);
    } else if (lower.contains('report')) {
      found++;
      _report(p, entry.key, entry.value, rep, accountId, stamp);
    } else if (lower.contains('coverage')) {
      found++;
      _coverage(p, entry.key, entry.value, rep, accountId, stamp);
    }
  }
  if (found == 0) {
    p.fileError = 'الملف مفيهوش شيت Sales Funnel ولا Report & plan ولا Coverage list.';
    return p;
  }
  p.accounts.addAll(fileAccounts.values);
  p.added += fileAccounts.length;

  // Count what is new against what is already here.
  for (final v in p.visits) {
    final i = store.sheets.visits.indexWhere((e) => e.id == v.id);
    if (i < 0) {
      p.added++;
    } else {
      p.skipped++;
    }
  }
  for (final o in p.opportunities) {
    final i = store.sheets.opportunities.indexWhere((e) => e.id == o.id);
    if (i < 0) {
      p.added++;
    } else {
      p.skipped++;
    }
  }
  for (final c in p.coverage) {
    final i = store.sheets.coverage.indexWhere((e) => e.id == c.id);
    if (i < 0) {
      p.added++;
    } else {
      p.skipped++;
    }
  }
  return p;
}

String _hash(String s) => sha256.convert(utf8.encode(s)).toString().substring(0, 20);

/// Trims and collapses spaces, and drops line breaks inside a cell.
String cleanText(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

bool _placeholder(String s) => s.contains('اكتب') || s.contains('اختار');

String _cell(List<String> r, int i) => i < r.length ? r[i] : '';

/// A date written as an Excel serial, an ISO date, or day/month/year with / - or ..
DateTime? parseLegacyDate(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return null;
  final n = double.tryParse(s);
  if (n != null) {
    if (n < 20000 || n > 80000) return null;
    final d = DateTime(1899, 12, 30).add(Duration(days: n.floor()));
    return DateTime(d.year, d.month, d.day);
  }
  final iso = RegExp(r'^(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(s);
  if (iso != null) return _ymd(int.parse(iso[1]!), int.parse(iso[2]!), int.parse(iso[3]!));
  final dmy = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{4})$').firstMatch(s);
  if (dmy != null) return _ymd(int.parse(dmy[3]!), int.parse(dmy[2]!), int.parse(dmy[1]!));
  return null;
}

DateTime? _ymd(int y, int m, int d) {
  if (m < 1 || m > 12 || d < 1 || d > 31 || y < 2000 || y > 2100) return null;
  final t = DateTime(y, m, d);
  return t.month == m ? t : null;
}

/// A number that may carry spaces, commas, a % sign or Arabic-Indic digits. Null when it is not one.
double? parseLegacyNumber(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return 0;
  const ar = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(ar[i], '$i');
  }
  s = s.replaceAll(RegExp(r'[,\s%]'), '');
  return double.tryParse(s);
}

// ---- Sales Funnel: header row has S / Account..., months from the column after "current situation".
void _funnel(ExchangePreview p, String sheet, List<List<String>> rows, Employee rep, String Function(String, {String area, String type}) account, DateTime stamp) {
  var head = -1;
  for (var i = 0; i < rows.length && i < 30; i++) {
    if (_cell(rows[i], 2).toLowerCase().contains('account') && _cell(rows[i], 4).toLowerCase().contains('items')) {
      head = i;
      break;
    }
  }
  if (head < 0) {
    p.errors.add(RowError(sheet, 1, 'header', 'مش لاقي صف العناوين (Account / Items).'));
    return;
  }
  final byId = <String, Opportunity>{};
  for (var i = head + 1; i < rows.length; i++) {
    final r = rows[i];
    final rowNo = i + 1;
    final accName = cleanText(_cell(r, 2));
    if (accName.isEmpty || _placeholder(accName)) continue;
    final months = <double>[];
    var bad = false;
    for (var m = 0; m < 12; m++) {
      final v = parseLegacyNumber(_cell(r, 11 + m));
      if (v == null || v < 0) {
        bad = true;
        p.errors.add(RowError(sheet, rowNo, 'month ${m + 1}', 'القيمة مش رقم صالح'));
        break;
      }
      months.add(v);
    }
    if (bad) continue;
    final offerRaw = _cell(r, 5).trim().toLowerCase();
    final offerDate = parseLegacyDate(_cell(r, 6));
    if (_cell(r, 6).trim().isNotEmpty && offerDate == null) {
      p.errors.add(RowError(sheet, rowNo, 'offer date', 'تاريخ العرض غير صالح'));
      continue;
    }
    final total = months.fold<double>(0, (a, b) => a + b);
    var firstMonth = 0;
    for (var m = 0; m < 12; m++) {
      if (months[m] > 0) {
        firstMonth = m + 1;
        break;
      }
    }
    final customer = cleanText(_cell(r, 7));
    final items = cleanText(_cell(r, 4));
    final id = 'L${_hash('opp|${rep.id}|${normalizeName(accName)}|${normalizeName(customer)}|${normalizeName(items)}')}';
    byId[id] = Opportunity(
      id: id,
      repId: rep.id,
      accountId: account(accName, area: cleanText(_cell(r, 3))),
      customer: _placeholder(customer) ? '' : customer,
      speciality: cleanText(_cell(r, 8)),
      mobile: cleanText(_cell(r, 9)),
      items: _placeholder(items) ? '' : items,
      offer: offerRaw == 'yes' || offerRaw == 'y' || offerRaw == 'نعم',
      offerDate: offerDate,
      status: _placeholder(_cell(r, 10)) ? '' : cleanText(_cell(r, 10)),
      expectedAmount: total,
      expectedMonth: firstMonth,
      updatedAt: stamp,
    );
  }
  p.opportunities.addAll(byId.values);
}

// ---- Report & plan: the daily report starts under the row with Day / Date / ACCOUNT.
void _report(ExchangePreview p, String sheet, List<List<String>> rows, Employee rep, String Function(String, {String area, String type}) account, DateTime stamp) {
  var head = -1;
  for (var i = 0; i < rows.length && i < 60; i++) {
    if (_cell(rows[i], 4).trim().toLowerCase() == 'day' && _cell(rows[i], 6).trim().toLowerCase() == 'account') {
      head = i;
      break;
    }
  }
  if (head < 0) {
    p.errors.add(RowError(sheet, 1, 'header', 'مش لاقي صف العناوين (Day / Date / ACCOUNT).'));
    return;
  }
  final byId = <String, Visit>{};
  for (var i = head + 1; i < rows.length; i++) {
    final r = rows[i];
    final rowNo = i + 1;
    final accName = cleanText(_cell(r, 6));
    if (accName.isEmpty || _placeholder(accName)) continue;
    final date = parseLegacyDate(_cell(r, 5));
    if (date == null) {
      p.errors.add(RowError(sheet, rowNo, 'Date', 'تاريخ الزيارة غير صالح'));
      continue;
    }
    final doneRaw = _cell(r, 12).trim().toUpperCase();
    bool? done;
    if (doneRaw == 'YES' || doneRaw == 'Y') done = true;
    if (doneRaw == 'NO' || doneRaw == 'N') done = false;
    if (doneRaw.isNotEmpty && done == null && !_placeholder(doneRaw)) {
      p.errors.add(RowError(sheet, rowNo, 'Visit done', 'القيمة لازم تبقى YES أو NO'));
      continue;
    }
    String text(int c) {
      final t = cleanText(_cell(r, c));
      return _placeholder(t) ? '' : t;
    }

    final customer = text(7);
    final id = 'L${_hash('visit|${rep.id}|${date.toIso8601String()}|${normalizeName(accName)}|${normalizeName(customer)}')}';
    byId[id] = Visit(
      id: id,
      repId: rep.id,
      date: date,
      accountId: account(accName),
      customer: customer,
      speciality: text(8),
      timePlanned: text(9),
      productPlanned: text(10),
      objective: text(11),
      done: done,
      notDoneReason: done == false ? 'غير مذكور في الملف' : '',
      productDiscussed: text(13),
      agreed: text(14),
      nextVisitNote: text(15),
      updatedAt: stamp,
    );
  }
  p.visits.addAll(byId.values);
}

// ---- Coverage list: months run Jan..Sep then Nov, Dec. October has no column.
void _coverage(ExchangePreview p, String sheet, List<List<String>> rows, Employee rep, String Function(String, {String area, String type}) account, DateTime stamp) {
  var head = -1;
  for (var i = 0; i < rows.length && i < 30; i++) {
    if (_cell(rows[i], 6).toLowerCase().contains('account name') && _cell(rows[i], 10).trim().toLowerCase() == 'jan') {
      head = i;
      break;
    }
  }
  if (head < 0) {
    p.errors.add(RowError(sheet, 1, 'header', 'مش لاقي صف العناوين (Account Name / jan ...).'));
    return;
  }
  var year = stamp.year;
  for (var i = 0; i < head && i < 10; i++) {
    for (final c in rows[i]) {
      final m = RegExp(r'20\d\d').firstMatch(c);
      if (m != null && c.toLowerCase().contains('coverage')) year = int.parse(m[0]!);
    }
  }
  const monthCols = [10, 11, 12, 13, 14, 15, 16, 17, 18, -1, 19, 20];
  final byId = <String, CoverageRow>{};
  for (var i = head + 1; i < rows.length; i++) {
    final r = rows[i];
    final rowNo = i + 1;
    final accName = cleanText(_cell(r, 6));
    if (accName.isEmpty || _placeholder(accName)) continue;
    final months = List<int>.filled(12, 0);
    var bad = false;
    for (var m = 0; m < 12; m++) {
      if (monthCols[m] < 0) continue;
      final v = parseLegacyNumber(_cell(r, monthCols[m]));
      if (v == null || v < 0 || v != v.roundToDouble()) {
        bad = true;
        p.errors.add(RowError(sheet, rowNo, 'month ${m + 1}', 'العدد لازم يبقى رقم صحيح'));
        break;
      }
      months[m] = v.round();
    }
    if (bad) continue;
    final id = account(accName, area: cleanText(_cell(r, 7)), type: cleanText(_cell(r, 8)));
    final cid = 'L${_hash('cov|${rep.id}|$year|$id')}';
    byId[cid] = CoverageRow(id: cid, repId: rep.id, year: year, accountId: id, months: months, updatedAt: stamp);
  }
  p.coverage.addAll(byId.values);
}
