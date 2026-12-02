import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import '../data/sheets_ops.dart';
import '../data/store.dart';
import '../export/xlsx_reader.dart';
import '../export/xlsx_writer.dart';
import '../ids.dart';
import '../models/employee.dart';
import '../models/sheets.dart';

/// The one file a rep sends to the manager (and the same shape is the backup).
/// Headers are fixed English names so a hand edit in Excel is caught, not guessed.
const int kExchangeVersion = 1;

const List<String> _metaCols = [
  'format_version', 'rep_id', 'rep_name', 'area', 'supervisor', 'export_datetime', 'export_seq', 'type',
  'period_from', 'period_to', 'app_version', 'checksum',
];
const List<String> _accountCols = ['account_id', 'name', 'type', 'area', 'market_class', 'customer_class', 'updated_at', 'deleted'];
const List<String> _coverageCols = [
  'coverage_id', 'year', 'account_id', 'm1', 'm2', 'm3', 'm4', 'm5', 'm6', 'm7', 'm8', 'm9', 'm10', 'm11', 'm12', 'updated_at', 'deleted',
];
const List<String> _visitCols = [
  'visit_id', 'date', 'account_id', 'customer', 'speciality', 'time_planned', 'product_planned', 'objective', 'done',
  'not_done_reason', 'product_discussed', 'agreed', 'next_visit_date', 'next_visit_note', 'updated_at', 'deleted',
];
const List<String> _oppCols = [
  'opp_id', 'account_id', 'customer', 'speciality', 'mobile', 'items', 'offer', 'offer_date', 'status', 'expected_amount',
  'expected_month', 'actual_amount', 'actual_date', 'updated_at', 'deleted',
];
const List<String> _lookupCols = ['list', 'value'];

const Map<String, List<String>> _dataSheets = {
  'Accounts': _accountCols,
  'Coverage': _coverageCols,
  'Visits': _visitCols,
  'Opportunities': _oppCols,
  'Lookups': _lookupCols,
};

String _t(DateTime? d) => d == null ? '' : d.toUtc().toIso8601String();
String _yn(bool b) => b ? 'Y' : 'N';
String _n(num v) => v == v.roundToDouble() ? v.round().toString() : v.toString();

String _checksum(Map<String, List<List<String>>> rows) {
  final b = StringBuffer();
  for (final name in _dataSheets.keys) {
    b.write('#$name\n');
    for (final r in rows[name] ?? const <List<String>>[]) {
      b.write(r.join('\u0001'));
      b.write('\n');
    }
  }
  return sha256.convert(utf8.encode(b.toString())).toString();
}

/// Builds the rep's exchange file. [backup] marks it as a full backup in the meta sheet.
/// Every cell is text so what is written is exactly what the checksum covers.
Uint8List buildExchangeFile(Store store, Employee rep, {bool backup = false, String supervisor = '', DateTime? now}) {
  final sh = store.sheets;
  final seq = (sh.exportSeq[rep.id] ?? 0) + 1;
  sh.exportSeq[rep.id] = seq;
  final at = now ?? DateTime.now();

  final rows = <String, List<List<String>>>{
    'Accounts': [
      for (final a in sh.accounts)
        if (a.repId == rep.id || a.repId.isEmpty) [a.id, a.name, a.type, a.area, a.marketClass, a.customerClass, _t(a.updatedAt), _yn(a.deleted)],
    ],
    'Coverage': [
      for (final c in sh.coverage)
        if (c.repId == rep.id) [c.id, '${c.year}', c.accountId, for (final m in c.months) '$m', _t(c.updatedAt), _yn(c.deleted)],
    ],
    'Visits': [
      for (final v in sh.visits)
        if (v.repId == rep.id)
          [
            v.id, _t(v.date), v.accountId, v.customer, v.speciality, v.timePlanned, v.productPlanned, v.objective,
            v.done == null ? '' : (v.done! ? 'YES' : 'NO'), v.notDoneReason, v.productDiscussed, v.agreed,
            _t(v.nextVisitDate), v.nextVisitNote, _t(v.updatedAt), _yn(v.deleted),
          ],
    ],
    'Opportunities': [
      for (final o in sh.opportunities)
        if (o.repId == rep.id)
          [
            o.id, o.accountId, o.customer, o.speciality, o.mobile, o.items, o.offer ? 'Yes' : 'No', _t(o.offerDate), o.status,
            _n(o.expectedAmount), '${o.expectedMonth}', _n(o.actualAmount), _t(o.actualDate), _t(o.updatedAt), _yn(o.deleted),
          ],
    ],
    'Lookups': [
      for (final v in sh.lookups.specialities) ['speciality', v],
      for (final v in sh.lookups.objectives) ['objective', v],
      for (final v in sh.lookups.accountTypes) ['account_type', v],
      for (final v in sh.lookups.areas) ['area', v],
      for (final v in sh.lookups.products) ['product', v],
    ],
  };

  final sheets = <XSheet>[];
  final meta = XSheet('_meta', widths: [14, 36, 24, 16, 16, 26, 12, 10, 12, 12, 12, 66]);
  final metaRow = [
    '$kExchangeVersion', rep.id, rep.name, rep.region, supervisor, _t(at), '$seq', backup ? 'backup' : 'exchange', '', '', '1',
    _checksum(rows),
  ];
  for (var i = 0; i < _metaCols.length; i++) {
    meta.put(i, 0, XCell.text(_metaCols[i], style: 1));
    meta.put(i, 1, XCell.text(metaRow[i]));
  }
  sheets.add(meta);
  for (final e in _dataSheets.entries) {
    final s = XSheet(e.key, widths: [for (var i = 0; i < e.value.length; i++) i == 0 ? 30 : 18]);
    for (var i = 0; i < e.value.length; i++) {
      s.put(i, 0, XCell.text(e.value[i], style: 1));
    }
    final data = rows[e.key]!;
    for (var r = 0; r < data.length; r++) {
      for (var c = 0; c < data[r].length; c++) {
        s.put(c, r + 1, XCell.text(data[r][c]));
      }
    }
    sheets.add(s);
  }
  return buildXlsx(sheets);
}

/// One problem found in a file, with where it is so the rep can fix it.
class RowError {
  RowError(this.sheet, this.row, this.column, this.reason);

  final String sheet;
  final int row;
  final String column;
  final String reason;
}

/// What an upload would do. Nothing is changed until [applyExchange] runs.
class ExchangePreview {
  /// Set when the whole file is refused. Nothing else in the preview is then meaningful.
  String? fileError;
  String fileName = '';
  String repName = '';
  String sourceRepId = '';
  int seq = 0;
  String checksum = '';
  bool isBackup = false;

  /// The employee the records will belong to, or null when a new rep will be created.
  Employee? repMatch;
  bool createRep = false;

  /// A file with this checksum was imported before, or its number is not newer.
  bool duplicate = false;
  bool older = false;

  final List<Account> accounts = [];
  final List<CoverageRow> coverage = [];
  final List<Visit> visits = [];
  final List<Opportunity> opportunities = [];
  final List<RowError> errors = [];

  /// File account id -> existing account id when the name matches one already here.
  final Map<String, String> accountMerge = {};
  final List<String> unknownLookups = [];

  int added = 0;
  int updated = 0;
  int skipped = 0;

  int get rejected => errors.map((e) => '${e.sheet}#${e.row}').toSet().length;
  bool get ok => fileError == null;
}

DateTime? _dt(String v) => v.trim().isEmpty ? null : DateTime.tryParse(v.trim());

/// Reads and checks a file. Never changes the store.
ExchangePreview previewExchange(Store store, Uint8List bytes, {String fileName = ''}) {
  final p = ExchangePreview()..fileName = fileName;
  XBook book;
  try {
    book = readXlsx(bytes);
  } on FormatException catch (e) {
    p.fileError = e.message;
    return p;
  }
  final meta = book.sheet('_meta');
  if (meta == null || meta.length < 2) {
    p.fileError = 'الملف ده مش ملف تبادل Apprisal (ورقة _meta ناقصة).';
    return p;
  }
  final head = meta[0];
  String m(String col) {
    final i = head.indexOf(col);
    return i < 0 ? '' : (meta[1].length > i ? meta[1][i] : '');
  }

  for (final c in _metaCols) {
    if (!head.contains(c)) {
      p.fileError = 'ورقة _meta ناقصة عمود $c.';
      return p;
    }
  }
  if (m('format_version') != '$kExchangeVersion') {
    p.fileError = 'نسخة صيغة الملف (${m('format_version')}) مش مدعومة.';
    return p;
  }
  final rows = <String, List<List<String>>>{};
  for (final e in _dataSheets.entries) {
    final s = book.sheet(e.key);
    if (s == null || s.isEmpty) {
      p.fileError = 'ورقة ${e.key} ناقصة من الملف.';
      return p;
    }
    for (var i = 0; i < e.value.length; i++) {
      if (s[0].length <= i || s[0][i] != e.value[i]) {
        p.fileError = 'ورقة ${e.key}: العمود ${i + 1} المفروض يبقى ${e.value[i]}. الملف اتعدّل بشكل يبوّظ الصيغة.';
        return p;
      }
    }
    rows[e.key] = [
      for (var r = 1; r < s.length; r++)
        if (s[r].any((c) => c.trim().isNotEmpty)) [for (var i = 0; i < e.value.length; i++) i < s[r].length ? s[r][i] : ''],
    ];
  }
  final sum = _checksum(rows);
  if (sum != m('checksum')) {
    p.fileError = 'الملف اتغيّر بعد التصدير (الـ checksum مش مطابق). اطلب من المندوب يصدّره تاني.';
    return p;
  }

  p.repName = m('rep_name');
  p.sourceRepId = m('rep_id');
  p.seq = int.tryParse(m('export_seq')) ?? 0;
  p.checksum = sum;
  p.isBackup = m('type') == 'backup';
  if (p.sourceRepId.trim().isEmpty) {
    p.fileError = 'ملف بدون كود مندوب.';
    return p;
  }

  final sh = store.sheets;
  // Which rep these records belong to here: same id, else the same name.
  for (final e in store.data.employees) {
    if (e.id == p.sourceRepId) p.repMatch = e;
  }
  if (p.repMatch == null) {
    final key = normalizeName(p.repName);
    for (final e in store.data.employees) {
      if (normalizeName(e.name) == key) p.repMatch = e;
    }
  }
  p.createRep = p.repMatch == null;
  final repId = p.repMatch?.id ?? p.sourceRepId;

  for (final i in sh.imports) {
    if (i['checksum'] == sum) p.duplicate = true;
    if (i['repSource'] == p.sourceRepId && ((i['seq'] as num?)?.toInt() ?? 0) >= p.seq) p.older = true;
  }

  // Accounts
  final fileAccountIds = <String>{};
  final names = {for (final a in sh.accounts) if (!a.deleted) normalizeName(a.name): a.id};
  for (var i = 0; i < rows['Accounts']!.length; i++) {
    final r = rows['Accounts']![i];
    final rowNo = i + 2;
    if (r[0].trim().isEmpty) {
      p.errors.add(RowError('Accounts', rowNo, 'account_id', 'الكود فاضي'));
      continue;
    }
    if (r[1].trim().isEmpty) {
      p.errors.add(RowError('Accounts', rowNo, 'name', 'اسم الحساب فاضي'));
      continue;
    }
    final at = _dt(r[6]);
    if (at == null) {
      p.errors.add(RowError('Accounts', rowNo, 'updated_at', 'تاريخ غير صالح'));
      continue;
    }
    fileAccountIds.add(r[0]);
    final existing = sh.account(r[0]);
    final byName = names[normalizeName(r[1])];
    if (existing == null && byName != null && byName != r[0]) {
      p.accountMerge[r[0]] = byName;
      p.skipped++;
      continue;
    }
    final a = Account(
      id: r[0], name: r[1].trim(), type: r[2], area: r[3], marketClass: r[4], customerClass: r[5], repId: '',
      deleted: r[7] == 'Y', updatedAt: at,
    );
    if (existing == null) {
      p.accounts.add(a);
      p.added++;
    } else if (at.isAfter(existing.updatedAt)) {
      p.accounts.add(a);
      p.updated++;
    } else {
      p.skipped++;
    }
  }
  String mapAccount(String id) => p.accountMerge[id] ?? id;
  bool accountKnown(String id) => id.isNotEmpty && (fileAccountIds.contains(id) || sh.account(mapAccount(id)) != null || sh.account(id) != null);

  // Visits
  final byId = <String, Visit>{};
  for (var i = 0; i < rows['Visits']!.length; i++) {
    final r = rows['Visits']![i];
    final rowNo = i + 2;
    final id = r[0].trim();
    String? bad;
    String col = '';
    final date = _dt(r[1]);
    final at = _dt(r[14]);
    if (id.isEmpty) {
      bad = 'الكود فاضي';
      col = 'visit_id';
    } else if (date == null) {
      bad = 'تاريخ الزيارة غير صالح';
      col = 'date';
    } else if (!accountKnown(r[2])) {
      bad = 'الحساب مش موجود';
      col = 'account_id';
    } else if (r[8] != '' && r[8] != 'YES' && r[8] != 'NO') {
      bad = 'القيمة لازم تبقى YES أو NO';
      col = 'done';
    } else if (r[8] == 'NO' && r[9].trim().isEmpty) {
      bad = 'زيارة لم تتم من غير سبب';
      col = 'not_done_reason';
    } else if (r[12].trim().isNotEmpty && _dt(r[12]) == null) {
      bad = 'تاريخ الزيارة القادمة غير صالح';
      col = 'next_visit_date';
    } else if (at == null) {
      bad = 'تاريخ التعديل غير صالح';
      col = 'updated_at';
    }
    if (bad != null) {
      p.errors.add(RowError('Visits', rowNo, col, bad));
      continue;
    }
    final v = Visit(
      id: id, repId: repId, date: date!.toLocal(), accountId: mapAccount(r[2]), customer: r[3], speciality: r[4], timePlanned: r[5],
      productPlanned: r[6], objective: r[7], done: r[8] == '' ? null : r[8] == 'YES', notDoneReason: r[9], productDiscussed: r[10],
      agreed: r[11], nextVisitDate: _dt(r[12])?.toLocal(), nextVisitNote: r[13], deleted: r[15] == 'Y', updatedAt: at!,
    );
    // The same id twice in one file: the last row wins.
    byId[id] = v;
  }
  p.visits.addAll(byId.values);
  for (final v in p.visits) {
    Visit? existing;
    for (final e in sh.visits) {
      if (e.id == v.id) existing = e;
    }
    if (existing == null) {
      p.added++;
    } else if (v.updatedAt.isAfter(existing.updatedAt)) {
      p.updated++;
    } else {
      p.skipped++;
    }
  }

  // Opportunities
  for (var i = 0; i < rows['Opportunities']!.length; i++) {
    final r = rows['Opportunities']![i];
    final rowNo = i + 2;
    final id = r[0].trim();
    final exp = num.tryParse(r[9].trim().isEmpty ? '0' : r[9]);
    final act = num.tryParse(r[11].trim().isEmpty ? '0' : r[11]);
    final month = int.tryParse(r[10].trim().isEmpty ? '0' : r[10]);
    final at = _dt(r[13]);
    String? bad;
    var col = '';
    if (id.isEmpty) {
      bad = 'الكود فاضي';
      col = 'opp_id';
    } else if (!accountKnown(r[1])) {
      bad = 'الحساب مش موجود';
      col = 'account_id';
    } else if (exp == null || exp < 0) {
      bad = 'المبلغ المتوقع لازم يبقى رقم موجب';
      col = 'expected_amount';
    } else if (act == null || act < 0) {
      bad = 'المبلغ الفعلي لازم يبقى رقم موجب';
      col = 'actual_amount';
    } else if (month == null || month < 0 || month > 12) {
      bad = 'شهر الإقفال من 1 إلى 12';
      col = 'expected_month';
    } else if (r[7].trim().isNotEmpty && _dt(r[7]) == null) {
      bad = 'تاريخ العرض غير صالح';
      col = 'offer_date';
    } else if (at == null) {
      bad = 'تاريخ التعديل غير صالح';
      col = 'updated_at';
    }
    if (bad != null) {
      p.errors.add(RowError('Opportunities', rowNo, col, bad));
      continue;
    }
    final o = Opportunity(
      id: id, repId: repId, accountId: mapAccount(r[1]), customer: r[2], speciality: r[3], mobile: r[4], items: r[5],
      offer: r[6].toLowerCase() == 'yes', offerDate: _dt(r[7])?.toLocal(), status: r[8], expectedAmount: exp!, expectedMonth: month!,
      actualAmount: act!, actualDate: _dt(r[12])?.toLocal(), deleted: r[14] == 'Y', updatedAt: at!,
    );
    p.opportunities.add(o);
    Opportunity? existing;
    for (final e in sh.opportunities) {
      if (e.id == id) existing = e;
    }
    if (existing == null) {
      p.added++;
    } else if (at.isAfter(existing.updatedAt)) {
      p.updated++;
    } else {
      p.skipped++;
    }
  }

  // Coverage
  for (var i = 0; i < rows['Coverage']!.length; i++) {
    final r = rows['Coverage']![i];
    final rowNo = i + 2;
    final year = int.tryParse(r[1]);
    final at = _dt(r[15]);
    String? bad;
    var col = '';
    final months = <int>[];
    for (var k = 0; k < 12; k++) {
      final n = int.tryParse(r[3 + k].trim().isEmpty ? '0' : r[3 + k]);
      if (n == null || n < 0 || n > 99) {
        bad = 'عدد الزيارات في الشهر من 0 إلى 99';
        col = 'm${k + 1}';
        break;
      }
      months.add(n);
    }
    if (r[0].trim().isEmpty) {
      bad = 'الكود فاضي';
      col = 'coverage_id';
    } else if (year == null) {
      bad = 'السنة غير صالحة';
      col = 'year';
    } else if (!accountKnown(r[2])) {
      bad = 'الحساب مش موجود';
      col = 'account_id';
    } else if (at == null) {
      bad = 'تاريخ التعديل غير صالح';
      col = 'updated_at';
    }
    if (bad != null) {
      p.errors.add(RowError('Coverage', rowNo, col, bad));
      continue;
    }
    final c = CoverageRow(
      id: r[0], repId: repId, year: year!, accountId: mapAccount(r[2]), months: months, deleted: r[16] == 'Y', updatedAt: at!,
    );
    p.coverage.add(c);
    CoverageRow? existing;
    for (final e in sh.coverage) {
      if (e.id == c.id) existing = e;
    }
    if (existing == null) {
      p.added++;
    } else if (at.isAfter(existing.updatedAt)) {
      p.updated++;
    } else {
      p.skipped++;
    }
  }

  // Lookups: a value this manager does not have is reported, never added on its own.
  for (final r in rows['Lookups']!) {
    final list = switch (r[0]) {
      'speciality' => sh.lookups.specialities,
      'objective' => sh.lookups.objectives,
      'account_type' => sh.lookups.accountTypes,
      'area' => sh.lookups.areas,
      'product' => sh.lookups.products,
      _ => null,
    };
    if (list != null && !list.any((e) => normalizeName(e) == normalizeName(r[1]))) {
      p.unknownLookups.add('${r[0]}: ${r[1]}');
    }
  }
  return p;
}

/// Applies a checked preview: adds new records, updates older ones, creates the rep
/// if needed, and writes one line in the import log. A duplicate file changes nothing.
Future<String?> applyExchange(Store store, ExchangePreview p) async {
  if (!p.ok) return p.fileError;
  if (p.duplicate) return 'الملف ده اتسجّل قبل كده. مفيش حاجة اتغيرت.';
  final sh = store.sheets;
  Employee? rep = p.repMatch;
  if (rep == null) {
    final now = DateTime.now();
    rep = Employee(id: p.sourceRepId, name: p.repName.trim().isEmpty ? 'مندوب' : p.repName.trim(), createdAt: now, updatedAt: now);
    store.data.employees.add(rep);
  }
  for (final a in p.accounts) {
    final i = sh.accounts.indexWhere((e) => e.id == a.id);
    if (i < 0) {
      sh.accounts.add(a);
    } else {
      sh.accounts[i] = a;
    }
  }
  for (final v in p.visits) {
    final i = sh.visits.indexWhere((e) => e.id == v.id);
    if (i < 0) {
      sh.visits.add(v);
    } else if (v.updatedAt.isAfter(sh.visits[i].updatedAt)) {
      sh.visits[i] = v;
    }
  }
  for (final o in p.opportunities) {
    final i = sh.opportunities.indexWhere((e) => e.id == o.id);
    if (i < 0) {
      sh.opportunities.add(o);
    } else if (o.updatedAt.isAfter(sh.opportunities[i].updatedAt)) {
      sh.opportunities[i] = o;
    }
  }
  for (final c in p.coverage) {
    final i = sh.coverage.indexWhere((e) => e.id == c.id);
    if (i < 0) {
      sh.coverage.add(c);
    } else if (c.updatedAt.isAfter(sh.coverage[i].updatedAt)) {
      sh.coverage[i] = c;
    }
  }
  sh.imports.add({
    'id': newId(),
    'at': DateTime.now().toIso8601String(),
    'file': p.fileName,
    'repSource': p.sourceRepId,
    'rep': rep.id,
    'seq': p.seq,
    'checksum': p.checksum,
    'added': p.added,
    'updated': p.updated,
    'skipped': p.skipped,
    'rejected': p.rejected,
  });
  await store.commit('استيراد ملف مندوب', '${rep.name}: أُضيف ${p.added}، حُدِّث ${p.updated}، تُرك ${p.skipped}، رُفض ${p.rejected}');
  return null;
}

/// The list of rejected rows as an Excel file the rep can fix from.
Uint8List importErrorsXlsx(ExchangePreview p) {
  final s = XSheet('import_errors', widths: [18, 8, 22, 50]);
  const heads = ['الورقة', 'الصف', 'العمود', 'السبب'];
  for (var i = 0; i < heads.length; i++) {
    s.put(i, 0, XCell.text(heads[i], style: 1));
  }
  for (var r = 0; r < p.errors.length; r++) {
    final e = p.errors[r];
    s.put(0, r + 1, XCell.text(e.sheet));
    s.put(1, r + 1, XCell.number(e.row, style: 0));
    s.put(2, r + 1, XCell.text(e.column));
    s.put(3, r + 1, XCell.text(e.reason));
  }
  return buildXlsx([s]);
}
