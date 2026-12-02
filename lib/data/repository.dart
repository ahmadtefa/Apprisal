import '../models/audit.dart';
import '../models/employee.dart';
import '../models/evaluation.dart';
import '../models/settings.dart';
import '../models/sheets.dart';

/// Everything the app stores, in one object. Local today; a remote
/// implementation can load and save the same shape later without touching screens.
class AppData {
  AppData({required this.employees, required this.evaluations, required this.settings, required this.audit, SheetsData? sheets})
      : sheets = sheets ?? SheetsData();

  final List<Employee> employees;
  final List<Evaluation> evaluations;
  AppSettings settings;
  final List<AuditEntry> audit;

  /// The rep's three work sheets. Older files without them load as empty sheets.
  final SheetsData sheets;

  static const int schemaVersion = 1;

  factory AppData.empty() => AppData(
        employees: <Employee>[],
        evaluations: <Evaluation>[],
        settings: AppSettings.defaults(),
        audit: <AuditEntry>[],
      );

  Employee? employeeById(String id) {
    for (final e in employees) {
      if (e.id == id) return e;
    }
    return null;
  }

  Evaluation? evaluationById(String id) {
    for (final e in evaluations) {
      if (e.id == id) return e;
    }
    return null;
  }

  Evaluation? evaluationFor(String employeeId, int year, int quarter) {
    for (final e in evaluations) {
      if (e.employeeId == employeeId && e.year == year && e.quarter == quarter) return e;
    }
    return null;
  }

  List<Evaluation> evaluationsOf(String employeeId) {
    final list = evaluations.where((e) => e.employeeId == employeeId).toList()
      ..sort((a, b) => (b.year * 4 + b.quarter).compareTo(a.year * 4 + a.quarter));
    return list;
  }

  List<Evaluation> evaluationsForQuarter(int year, int quarter) {
    final list = evaluations.where((e) => e.year == year && e.quarter == quarter).toList()
      ..sort((a, b) => b.managerTotal.compareTo(a.managerTotal));
    return list;
  }

  /// [forExport] leaves every PIN out: a file that moves between devices never carries one.
  Map<String, dynamic> toJson({bool forExport = false}) => {
        'schemaVersion': schemaVersion,
        'employees': [for (final e in employees) e.toJson(withPin: !forExport)],
        'evaluations': [for (final e in evaluations) e.toJson()],
        'settings': settings.toJson(withPin: !forExport),
        'audit': [for (final a in audit) a.toJson()],
        'sheets': sheets.toJson(),
      };

  factory AppData.fromJson(Map<String, dynamic> j) => AppData(
        employees: [
          for (final e in (j['employees'] as List? ?? const [])) Employee.fromJson((e as Map).cast<String, dynamic>()),
        ],
        evaluations: [
          for (final e in (j['evaluations'] as List? ?? const [])) Evaluation.fromJson((e as Map).cast<String, dynamic>()),
        ],
        settings: j['settings'] is Map
            ? AppSettings.fromJson((j['settings'] as Map).cast<String, dynamic>())
            : AppSettings.defaults(),
        audit: [
          for (final a in (j['audit'] as List? ?? const [])) AuditEntry.fromJson((a as Map).cast<String, dynamic>()),
        ],
        sheets: j['sheets'] is Map ? SheetsData.fromJson((j['sheets'] as Map).cast<String, dynamic>()) : null,
      );
}

abstract class Repository {
  Future<AppData> load();
  Future<void> save(AppData data);
}

/// What an import changed, so the app can report it in Arabic instead of
/// silently replacing the shop's data.
class MergeReport {
  MergeReport();

  int addedEmployees = 0;
  int updatedEmployees = 0;
  int skippedEmployees = 0;
  int addedEvaluations = 0;
  int updatedEvaluations = 0;
  int skippedEvaluations = 0;
  int addedSheets = 0;
  int updatedSheets = 0;
  int skippedSheets = 0;

  bool get changed => addedEmployees + updatedEmployees + addedEvaluations + updatedEvaluations + addedSheets + updatedSheets > 0;

  String get summary =>
      'الموظفون: أُضيف $addedEmployees، حُدِّث $updatedEmployees، تُرك $skippedEmployees. '
      'التقييمات: أُضيف $addedEvaluations، حُدِّث $updatedEvaluations، تُرك $skippedEvaluations. '
      'الشيتات: أُضيف $addedSheets، حُدِّث $updatedSheets، تُرك $skippedSheets.';
}

/// Merges an imported file into the data already on this device, by id.
///
/// The newer record wins on a clash, but a signed evaluation on this device is
/// never replaced by a draft from another device: a signature is not undone by
/// an import.
MergeReport mergeInto(AppData target, AppData incoming) {
  final report = MergeReport();

  for (final inc in incoming.employees) {
    final at = target.employees.indexWhere((e) => e.id == inc.id);
    if (at < 0) {
      target.employees.add(inc);
      report.addedEmployees++;
    } else if (inc.updatedAt.isAfter(target.employees[at].updatedAt)) {
      inc.pin = target.employees[at].pin;
      target.employees[at] = inc;
      report.updatedEmployees++;
    } else {
      report.skippedEmployees++;
    }
  }

  for (final inc in incoming.evaluations) {
    final at = target.evaluations.indexWhere((e) => e.id == inc.id);
    if (at < 0) {
      target.evaluations.add(inc);
      report.addedEvaluations++;
      continue;
    }
    final existing = target.evaluations[at];
    if (existing.isSigned && !inc.isSigned) {
      report.skippedEvaluations++;
    } else if (inc.updatedAt.isAfter(existing.updatedAt)) {
      target.evaluations[at] = inc;
      report.updatedEvaluations++;
    } else {
      report.skippedEvaluations++;
    }
  }

  int sheetsAdded = 0;
  int sheetsUpdated = 0;
  int sheetsSkipped = 0;
  void mergeRecords<T>(List<T> into, List<T> from, String Function(T) id, DateTime Function(T) at) {
    for (final inc in from) {
      final i = into.indexWhere((e) => id(e) == id(inc));
      if (i < 0) {
        into.add(inc);
        sheetsAdded++;
      } else if (at(inc).isAfter(at(into[i]))) {
        into[i] = inc;
        sheetsUpdated++;
      } else {
        sheetsSkipped++;
      }
    }
  }

  final ts = target.sheets;
  final inSheets = incoming.sheets;
  mergeRecords<Account>(ts.accounts, inSheets.accounts, (e) => e.id, (e) => e.updatedAt);
  mergeRecords<Visit>(ts.visits, inSheets.visits, (e) => e.id, (e) => e.updatedAt);
  mergeRecords<Opportunity>(ts.opportunities, inSheets.opportunities, (e) => e.id, (e) => e.updatedAt);
  mergeRecords<CoverageRow>(ts.coverage, inSheets.coverage, (e) => e.id, (e) => e.updatedAt);
  report
    ..addedSheets = sheetsAdded
    ..updatedSheets = sheetsUpdated
    ..skippedSheets = sheetsSkipped;
  for (final list in [
    [ts.lookups.specialities, inSheets.lookups.specialities],
    [ts.lookups.objectives, inSheets.lookups.objectives],
    [ts.lookups.accountTypes, inSheets.lookups.accountTypes],
    [ts.lookups.areas, inSheets.lookups.areas],
    [ts.lookups.products, inSheets.lookups.products],
  ]) {
    for (final v in list[1]) {
      if (!list[0].contains(v)) list[0].add(v);
    }
  }

  // Settings are never merged: they describe this device's form and guards.
  return report;
}
