import '../ids.dart';
import '../models/sheets.dart';
import 'store.dart';

/// Rules for the three sheets. Every change is stamped with the time so a file
/// sent later can be merged by "newest wins". Nothing is ever removed: a
/// deleted record is only hidden.
extension SheetsOps on Store {
  SheetsData get sheets => data.sheets;

  List<Account> accountsOf(String repId) => [
        for (final a in sheets.accounts)
          if (!a.deleted && (a.repId.isEmpty || a.repId == repId)) a,
      ]..sort((a, b) => a.name.compareTo(b.name));

  List<Visit> visitsOf(String repId) => [
        for (final v in sheets.visits)
          if (!v.deleted && v.repId == repId) v,
      ]..sort((a, b) => a.date.compareTo(b.date));

  List<Opportunity> opportunitiesOf(String repId) => [
        for (final o in sheets.opportunities)
          if (!o.deleted && o.repId == repId) o,
      ];

  List<CoverageRow> coverageOf(String repId, int year) => [
        for (final c in sheets.coverage)
          if (!c.deleted && c.repId == repId && c.year == year) c,
      ];

  Future<Account> addAccount(String name, {String type = '', String area = '', String repId = ''}) async {
    final clean = name.trim();
    final key = normalizeName(clean);
    for (final a in sheets.accounts) {
      if (!a.deleted && normalizeName(a.name) == key) return a;
    }
    final a = Account(id: newId(), name: clean, type: type, area: area, repId: repId, updatedAt: DateTime.now());
    sheets.accounts.add(a);
    await commit('حساب جديد', clean);
    return a;
  }

  Future<void> saveAccount(Account a) async {
    a.updatedAt = DateTime.now();
    await commit('تعديل حساب', a.name);
  }

  /// null when saved, otherwise the Arabic reason it was refused.
  Future<String?> saveVisit(Visit v, {bool isNew = false}) async {
    if (v.accountId.isEmpty) return 'اختر الحساب أولًا.';
    if (v.done == false && v.notDoneReason.trim().isEmpty) return 'اكتب سبب عدم إتمام الزيارة.';
    v.updatedAt = DateTime.now();
    if (isNew) sheets.visits.add(v);
    await commit(isNew ? 'زيارة جديدة' : 'تعديل زيارة', sheets.accountName(v.accountId));
    return null;
  }

  Future<void> deleteVisit(Visit v) async {
    v.deleted = true;
    v.updatedAt = DateTime.now();
    await commit('حذف زيارة', sheets.accountName(v.accountId));
  }

  Future<String?> saveOpportunity(Opportunity o, {bool isNew = false}) async {
    if (o.accountId.isEmpty) return 'اختر الحساب أولًا.';
    if (o.expectedAmount < 0 || o.actualAmount < 0) return 'المبلغ لازم يكون رقمًا موجبًا.';
    if (o.expectedMonth < 0 || o.expectedMonth > 12) return 'شهر الإقفال من 1 إلى 12.';
    o.updatedAt = DateTime.now();
    if (isNew) sheets.opportunities.add(o);
    await commit(isNew ? 'فرصة جديدة' : 'تعديل فرصة', sheets.accountName(o.accountId));
    return null;
  }

  Future<void> deleteOpportunity(Opportunity o) async {
    o.deleted = true;
    o.updatedAt = DateTime.now();
    await commit('حذف فرصة', sheets.accountName(o.accountId));
  }

  /// One coverage row per rep, account and year: asking twice returns the same row.
  Future<CoverageRow> ensureCoverage(String repId, int year, String accountId) async {
    for (final c in sheets.coverage) {
      if (c.repId == repId && c.year == year && c.accountId == accountId) {
        if (c.deleted) {
          c.deleted = false;
          c.updatedAt = DateTime.now();
          await commit('تغطية', sheets.accountName(accountId));
        }
        return c;
      }
    }
    final c = CoverageRow(id: newId(), repId: repId, year: year, accountId: accountId, updatedAt: DateTime.now());
    sheets.coverage.add(c);
    await commit('تغطية جديدة', sheets.accountName(accountId));
    return c;
  }

  Future<String?> saveCoverage(CoverageRow c) async {
    for (final m in c.months) {
      if (m < 0 || m > 99) return 'عدد الزيارات في الشهر من 0 إلى 99.';
    }
    c.updatedAt = DateTime.now();
    await commit('تعديل تغطية', sheets.accountName(c.accountId));
    return null;
  }

  Future<void> deleteCoverage(CoverageRow c) async {
    c.deleted = true;
    c.updatedAt = DateTime.now();
    await commit('حذف تغطية', sheets.accountName(c.accountId));
  }

  /// Adds a value to a drop-down list the manager owns. Returns false when it is
  /// empty or already there.
  Future<bool> addLookup(List<String> list, String value) async {
    final v = value.trim();
    if (v.isEmpty || list.any((e) => normalizeName(e) == normalizeName(v))) return false;
    list.add(v);
    await commit('قائمة', v);
    return true;
  }

  Future<void> removeLookup(List<String> list, String value) async {
    list.remove(value);
    await commit('قائمة', 'حذف $value');
  }
}

/// A name with the spelling differences hand-typing makes removed, so
/// «مستشفى دار الشفا» and «مستشفي  دار الشفاء» are the same account.
String normalizeName(String s) {
  var t = s.trim().toLowerCase();
  t = t.replaceAll(RegExp(r'[\u064B-\u065F\u0640]'), '');
  t = t.replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ى', 'ي').replaceAll('ة', 'ه').replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  t = t.replaceAll(RegExp(r'ء(?=\s|$)'), '').replaceAll(RegExp(r'\s+'), ' ');
  return t;
}
