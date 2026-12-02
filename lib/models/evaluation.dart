import '../scoring/scoring.dart';
import 'settings.dart';
import 'template.dart';

/// What one line holds on one evaluation.
///
/// A [LineKind.score] line holds a self score and a manager score. A measured
/// line (percent, bands, toggle) holds the measured value instead, and both
/// columns show the same computed score.
class LineEntry {
  LineEntry({this.self, this.manager, this.input, this.target, this.flag});

  int? self;
  int? manager;

  /// The measured figure on a percent line (the sales achieved) or the count on
  /// a bands line (customers, items).
  num? input;

  /// The target the [input] is measured against, on the sales target line only.
  num? target;
  bool? flag;

  bool get isEmpty => self == null && manager == null && input == null && flag == null;

  LineEntry copy() => LineEntry(self: self, manager: manager, input: input, target: target, flag: flag);

  Map<String, dynamic> toJson() => {
        if (self != null) 'self': self,
        if (manager != null) 'manager': manager,
        if (input != null) 'input': input,
        if (target != null) 'target': target,
        if (flag != null) 'flag': flag,
      };

  factory LineEntry.fromJson(Map<String, dynamic> j) => LineEntry(
        self: (j['self'] as num?)?.toInt(),
        manager: (j['manager'] as num?)?.toInt(),
        input: j['input'] as num?,
        target: j['target'] as num?,
        flag: j['flag'] is bool ? j['flag'] as bool : null,
      );
}

/// One rep's evaluation for one quarter.
///
/// The template is copied into the evaluation when it is created, so a weight
/// changed later in settings never rewrites an evaluation already scored or signed.
class Evaluation {
  Evaluation({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.region,
    required this.department,
    required this.year,
    required this.quarter,
    required this.template,
    Map<String, LineEntry>? lines,
    this.status = 'draft',
    this.managerName = '',
    this.managerSignedAt,
    this.employeeSignature = '',
    this.employeeSignedAt,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  }) : lines = lines ?? <String, LineEntry>{};

  final String id;
  final String employeeId;

  /// The rep's name, region and department as they were when the evaluation was
  /// created, so an old sheet still reads the way it was signed.
  String employeeName;
  String region;
  String department;
  final int year;
  final int quarter;

  /// The template this evaluation is scored with. Kept with the evaluation.
  ScoreTemplate template;
  final Map<String, LineEntry> lines;

  /// draft or signed. A signed evaluation is read-only until it is reopened.
  String status;
  String managerName;
  DateTime? managerSignedAt;
  String employeeSignature;
  DateTime? employeeSignedAt;
  String notes;
  final DateTime createdAt;
  DateTime updatedAt;

  bool get isSigned => status == 'signed';

  String get quarterLabel => 'الربع $quarter / $year';

  LineEntry entry(String lineKey) => lines.putIfAbsent(lineKey, () => LineEntry());

  int _sum({required bool self}) {
    var total = 0;
    for (final line in template.allLines) {
      final e = lines[line.key];
      if (e == null) continue;
      total += scoreForLine(
        line,
        typed: self ? e.self : e.manager,
        input: e.input,
        target: e.target,
        flag: e.flag,
      );
    }
    return total;
  }

  int _groupSum(ScoreGroup g, {required bool self}) {
    var total = 0;
    for (final line in g.lines) {
      final e = lines[line.key];
      if (e == null) continue;
      total += scoreForLine(line, typed: self ? e.self : e.manager, input: e.input, target: e.target, flag: e.flag);
    }
    return total;
  }

  int groupManager(ScoreGroup g) => _groupSum(g, self: false);
  int groupSelf(ScoreGroup g) => _groupSum(g, self: true);

  num groupPercent(ScoreGroup g) {
    final max = g.max;
    if (max <= 0) return 0;
    return groupManager(g) * 100 / max;
  }

  int sectionManager(ScoreSection s) {
    var total = 0;
    for (final g in s.groups) {
      total += _groupSum(g, self: false);
    }
    return total;
  }

  int sectionSelf(ScoreSection s) {
    var total = 0;
    for (final g in s.groups) {
      total += _groupSum(g, self: true);
    }
    return total;
  }

  num sectionPercent(ScoreSection s) {
    final max = s.max;
    if (max <= 0) return 0;
    return sectionManager(s) * 100 / max;
  }

  int get maxTotal => template.total;
  int get managerTotal => _sum(self: false);
  int get selfTotal => _sum(self: true);

  num get percent {
    final max = maxTotal;
    if (max <= 0) return 0;
    return managerTotal * 100 / max;
  }

  String rating(List<RatingBand> bands) => ratingFor(percent, bands);

  /// Lines still untouched, counted so the screen can say what is missing.
  int get missingLines {
    var missing = 0;
    for (final line in template.allLines) {
      final e = lines[line.key];
      if (e == null || e.isEmpty) missing++;
    }
    return missing;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'employeeId': employeeId,
        'employeeName': employeeName,
        'region': region,
        'department': department,
        'year': year,
        'quarter': quarter,
        'template': template.toJson(),
        'lines': {for (final e in lines.entries) e.key: e.value.toJson()},
        'status': status,
        'managerName': managerName,
        'managerSignedAt': managerSignedAt?.toIso8601String(),
        'employeeSignature': employeeSignature,
        'employeeSignedAt': employeeSignedAt?.toIso8601String(),
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Evaluation.fromJson(Map<String, dynamic> j) => Evaluation(
        id: '${j['id'] ?? ''}',
        employeeId: '${j['employeeId'] ?? ''}',
        employeeName: '${j['employeeName'] ?? ''}',
        region: '${j['region'] ?? ''}',
        department: '${j['department'] ?? ''}',
        year: (j['year'] as num?)?.toInt() ?? DateTime.now().year,
        quarter: (j['quarter'] as num?)?.toInt() ?? 1,
        template: j['template'] is Map
            ? ScoreTemplate.fromJson((j['template'] as Map).cast<String, dynamic>())
            : ScoreTemplate.standard(),
        lines: {
          for (final e in ((j['lines'] as Map?) ?? const {}).entries)
            '${e.key}': LineEntry.fromJson((e.value as Map).cast<String, dynamic>()),
        },
        status: '${j['status'] ?? 'draft'}',
        managerName: '${j['managerName'] ?? ''}',
        managerSignedAt: DateTime.tryParse('${j['managerSignedAt']}'),
        employeeSignature: '${j['employeeSignature'] ?? ''}',
        employeeSignedAt: DateTime.tryParse('${j['employeeSignedAt']}'),
        notes: '${j['notes'] ?? ''}',
        createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
        updatedAt: DateTime.tryParse('${j['updatedAt']}') ?? DateTime.now(),
      );
}
