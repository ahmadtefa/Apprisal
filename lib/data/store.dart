import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../alerts/alerts.dart';
import '../ids.dart';
import '../models/audit.dart';
import '../models/employee.dart';
import '../models/evaluation.dart';
import '../models/settings.dart';
import '../models/template.dart';
import 'repository.dart';

String pinHash(String pin) => sha256.convert(utf8.encode(pin.trim())).toString();

/// The app's state and its rules. Screens talk to this, never to a repository.
class Store extends ChangeNotifier {
  Store(this._repo);

  final Repository _repo;

  AppData data = AppData.empty();
  bool loaded = false;

  AppSettings get settings => data.settings;

  Future<void> load() async {
    data = await _repo.load();
    loaded = true;
    notifyListeners();
  }

  Future<void> _persist() async {
    await _repo.save(data);
    notifyListeners();
  }

  void _audit(String action, String detail, {String by = ''}) {
    data.audit.add(AuditEntry(at: DateTime.now(), action: action, detail: detail, by: by));
    if (data.audit.length > 2000) data.audit.removeRange(0, data.audit.length - 2000);
  }

  /// Saves whatever the caller changed in [data] and records it in the log.
  Future<void> commit(String action, String detail) async {
    _audit(action, detail);
    await _persist();
  }

  Employee? employee(String id) => data.employeeById(id);

  List<Employee> get employees {
    final list = List<Employee>.from(data.employees)..sort((a, b) => a.name.compareTo(b.name));
    return list;
  }

  Future<Employee> addEmployee({required String name, String region = '', String department = ''}) async {
    final now = DateTime.now();
    final e = Employee(
      id: newId(),
      name: name.trim(),
      region: region.trim(),
      department: department.trim(),
      createdAt: now,
      updatedAt: now,
    );
    data.employees.add(e);
    _audit('موظف جديد', e.name);
    await _persist();
    return e;
  }

  Future<void> updateEmployee(Employee e) async {
    e.updatedAt = DateTime.now();
    _audit('تعديل موظف', e.name);
    await _persist();
  }

  /// Deactivating is the only way out: someone with an evaluation is never
  /// removed, so the history of a quarter keeps its name.
  Future<void> setEmployeeActive(Employee e, bool active) async {
    e.active = active;
    e.updatedAt = DateTime.now();
    _audit(active ? 'تنشيط موظف' : 'إيقاف موظف', e.name);
    await _persist();
  }

  Evaluation? evaluationFor(String employeeId, int year, int quarter) =>
      data.evaluationFor(employeeId, year, quarter);

  /// One evaluation per rep per quarter. Asking twice returns the same sheet.
  Future<Evaluation> ensureEvaluation(Employee emp, int year, int quarter) async {
    final existing = data.evaluationFor(emp.id, year, quarter);
    if (existing != null) return existing;
    final now = DateTime.now();
    final e = Evaluation(
      id: newId(),
      employeeId: emp.id,
      employeeName: emp.name,
      region: emp.region,
      department: emp.department,
      year: year,
      quarter: quarter,
      template: settings.template,
      createdAt: now,
      updatedAt: now,
    );
    data.evaluations.add(e);
    _audit('تقييم جديد', '${emp.name} - الربع $quarter / $year');
    await _persist();
    return e;
  }

  /// Saves a draft. A signed sheet is refused here: it has to be reopened first.
  Future<String?> saveDraft(Evaluation e) async {
    if (e.isSigned) return 'التقييم موقَّع ومقفول. لازم يتفتح تاني قبل أي تعديل.';
    e.updatedAt = DateTime.now();
    await _persist();
    return null;
  }

  /// Sign-off locks the sheet with the manager's name and the date.
  Future<String?> signOff(Evaluation e, {required String managerName, String employeeSignature = ''}) async {
    if (e.isSigned) return 'التقييم موقَّع بالفعل.';
    final name = managerName.trim();
    if (name.isEmpty) return 'اكتب اسم المدير المباشر قبل التوقيع.';
    final missing = missingManagerInputs(e);
    if (missing.isNotEmpty) {
      final more = missing.length > 1 ? ' وغيره' : '';
      return 'فيه ${missing.length} بند لسه من غير درجة من المدير: ${missing.first}$more. كمّل البنود قبل التوقيع.';
    }
    e.status = 'signed';
    e.managerName = name;
    e.managerSignedAt = DateTime.now();
    e.employeeSignature = employeeSignature.trim();
    if (e.employeeSignature.isNotEmpty) e.employeeSignedAt = DateTime.now();
    e.updatedAt = DateTime.now();
    _audit('توقيع تقييم', '${e.employeeName} - ${e.quarterLabel}', by: name);
    await _persist();
    return null;
  }

  /// Reopening needs the permission to be on and the PIN to match, and it leaves
  /// a trail naming who did it.
  Future<String?> reopen(Evaluation e, {required String pin, String by = ''}) async {
    if (!e.isSigned) return 'التقييم مش موقَّع، فمش محتاج إعادة فتح.';
    if (!settings.allowReopen) return 'إعادة فتح التقييمات مقفولة من الإعدادات.';
    if (settings.reopenPinHash.isEmpty) return 'مفيش رقم سري مضبوط لإعادة الفتح. اضبطه من الإعدادات.';
    if (pinHash(pin) != settings.reopenPinHash) return 'الرقم السري غلط.';
    e.status = 'draft';
    e.managerSignedAt = null;
    e.employeeSignedAt = null;
    e.updatedAt = DateTime.now();
    _audit('إعادة فتح تقييم', '${e.employeeName} - ${e.quarterLabel}', by: by.trim());
    await _persist();
    return null;
  }

  /// The lines the manager still has to score, in reading order.
  List<String> missingManagerInputs(Evaluation e) {
    final missing = <String>[];
    for (final line in e.template.allLines) {
      final entry = e.lines[line.key];
      if (entry == null || entry.isEmpty) {
        missing.add(line.label);
        continue;
      }
      if (line.kind == LineKind.score && entry.manager == null) {
        missing.add(line.label);
      } else if ((line.kind == LineKind.percent || line.kind == LineKind.bands) && entry.input == null) {
        missing.add(line.label);
      } else if (line.kind == LineKind.toggle && entry.flag == null) {
        missing.add(line.label);
      }
    }
    return missing;
  }

  Future<void> saveSettings(AppSettings s) async {
    data.settings = s;
    _audit('تعديل الإعدادات', 'أوزان النموذج أو التقديرات');
    await _persist();
  }

  /// Saves the alert day limits. Returns why they were refused, or null when saved
  /// (the old limits stay as they were on a refusal).
  Future<String?> saveAlertRules(AlertRules rules) async {
    final bad = AlertRules.check(rules.offerDays) ?? AlertRules.check(rules.accountDays);
    if (bad != null) return bad;
    data.settings.alertRules = rules;
    _audit('تعديل حدود التنبيهات', 'عروض ${rules.offerDays.join('/')} حسابات ${rules.accountDays.join('/')}');
    await _persist();
    return null;
  }

  String exportJson() => const JsonEncoder.withIndent('  ').convert(data.toJson());

  Future<MergeReport> importJson(String text) async {
    final decoded = jsonDecode(text);
    if (decoded is! Map) throw const FormatException('الملف مش ملف بيانات Apprisal.');
    final incoming = AppData.fromJson(decoded.cast<String, dynamic>());
    final report = mergeInto(data, incoming);
    _audit('استيراد بيانات', report.summary);
    await _persist();
    return report;
  }
}
