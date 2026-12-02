/// The scoring template: what the paper form is, in data.
///
/// Every weight lives here and is stored with the app's settings, so a shop can
/// re-cut the weights without a code change. A signed evaluation keeps its own
/// copy of the template it was scored with, so changing a weight later never
/// rewrites a grade that was already signed.
library;

/// How one line's score is produced.
///
/// * [score]   the manager types a score from 0 to the line's max (the rep types
///             a self score on the same line).
/// * [percent] one measured percentage, and the score is that share of the max.
/// * [bands]   one measured count, and the score is the first band it reaches.
/// * [toggle]  yes or no: the full max, or zero.
enum LineKind { score, percent, bands, toggle }

class ScoreBand {
  const ScoreBand({required this.atLeast, required this.score});

  /// The count at which this band starts (inclusive).
  final num atLeast;
  final int score;

  Map<String, dynamic> toJson() => {'atLeast': atLeast, 'score': score};

  factory ScoreBand.fromJson(Map<String, dynamic> j) =>
      ScoreBand(atLeast: (j['atLeast'] as num?) ?? 0, score: (j['score'] as num?)?.toInt() ?? 0);
}

class ScoreLine {
  const ScoreLine({
    required this.key,
    required this.label,
    required this.max,
    this.kind = LineKind.score,
    this.bands = const <ScoreBand>[],
    this.hint = '',
  });

  /// Stable identity, never shown to the user and never changed by a rename.
  final String key;
  final String label;
  final int max;
  final LineKind kind;
  final List<ScoreBand> bands;

  /// A short Arabic note shown under the line, e.g. how the bands work.
  final String hint;

  ScoreLine copyWith({String? label, int? max, String? hint, List<ScoreBand>? bands}) => ScoreLine(
        key: key,
        label: label ?? this.label,
        max: max ?? this.max,
        kind: kind,
        bands: bands ?? this.bands,
        hint: hint ?? this.hint,
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'label': label,
        'max': max,
        'kind': kind.name,
        'hint': hint,
        if (bands.isNotEmpty) 'bands': [for (final b in bands) b.toJson()],
      };

  factory ScoreLine.fromJson(Map<String, dynamic> j) => ScoreLine(
        key: '${j['key'] ?? ''}',
        label: '${j['label'] ?? ''}',
        max: (j['max'] as num?)?.toInt() ?? 0,
        kind: LineKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => LineKind.score),
        bands: [
          for (final b in (j['bands'] as List? ?? const [])) ScoreBand.fromJson((b as Map).cast<String, dynamic>()),
        ],
        hint: '${j['hint'] ?? ''}',
      );
}

/// A competency (or, in the sales section, a single measured line) made of lines.
class ScoreGroup {
  const ScoreGroup({required this.key, required this.label, required this.lines});

  final String key;
  final String label;
  final List<ScoreLine> lines;

  int get max => lines.fold(0, (a, l) => a + l.max);

  ScoreGroup copyWith({String? label, List<ScoreLine>? lines}) =>
      ScoreGroup(key: key, label: label ?? this.label, lines: lines ?? this.lines);

  Map<String, dynamic> toJson() => {'key': key, 'label': label, 'lines': [for (final l in lines) l.toJson()]};

  factory ScoreGroup.fromJson(Map<String, dynamic> j) => ScoreGroup(
        key: '${j['key'] ?? ''}',
        label: '${j['label'] ?? ''}',
        lines: [for (final l in (j['lines'] as List? ?? const [])) ScoreLine.fromJson((l as Map).cast<String, dynamic>())],
      );
}

class ScoreSection {
  const ScoreSection({required this.key, required this.label, required this.groups});

  final String key;
  final String label;
  final List<ScoreGroup> groups;

  int get max => groups.fold(0, (a, g) => a + g.max);

  ScoreSection copyWith({String? label, List<ScoreGroup>? groups}) =>
      ScoreSection(key: key, label: label ?? this.label, groups: groups ?? this.groups);

  Map<String, dynamic> toJson() => {'key': key, 'label': label, 'groups': [for (final g in groups) g.toJson()]};

  factory ScoreSection.fromJson(Map<String, dynamic> j) => ScoreSection(
        key: '${j['key'] ?? ''}',
        label: '${j['label'] ?? ''}',
        groups: [for (final g in (j['groups'] as List? ?? const [])) ScoreGroup.fromJson((g as Map).cast<String, dynamic>())],
      );
}

class ScoreTemplate {
  const ScoreTemplate({required this.sections});

  final List<ScoreSection> sections;

  /// The full mark: the sum of every line, 500 on the paper form as delivered.
  int get total => sections.fold(0, (a, s) => a + s.max);

  /// Every line in the template, in reading order.
  Iterable<ScoreLine> get allLines sync* {
    for (final s in sections) {
      for (final g in s.groups) {
        yield* g.lines;
      }
    }
  }

  ScoreLine? line(String key) {
    for (final l in allLines) {
      if (l.key == key) return l;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {'sections': [for (final s in sections) s.toJson()]};

  factory ScoreTemplate.fromJson(Map<String, dynamic> j) => ScoreTemplate(
        sections: [for (final s in (j['sections'] as List? ?? const [])) ScoreSection.fromJson((s as Map).cast<String, dynamic>())],
      );

  /// The paper form the shop sent: 500 marks over four sections.
  ///
  /// The paper's own footer says 200, but its lines add to 300 + 100 + 31 + 69 = 500,
  /// so the app scores out of 500 and the percentage is score / 500.
  static ScoreTemplate standard() {
    ScoreLine fixed(String key, String label, int max, {String hint = ''}) =>
        ScoreLine(key: key, label: label, max: max, kind: LineKind.toggle, hint: hint);

    ScoreLine measured(String key, String label, int max, LineKind kind,
            {List<ScoreBand> bands = const [], String hint = ''}) =>
        ScoreLine(key: key, label: label, max: max, kind: kind, bands: bands, hint: hint);

    ScoreGroup single(String key, String label, ScoreLine line) => ScoreGroup(key: key, label: label, lines: [line]);

    List<ScoreLine> four(String key, int each, {int? lastLine}) => [
          for (var i = 1; i <= 4; i++)
            ScoreLine(key: '$key.$i', label: 'بند $i', max: i == 4 && lastLine != null ? lastLine : each),
        ];

    return ScoreTemplate(sections: [
      ScoreSection(key: 'sales', label: 'المبيعات', groups: [
        single('sales.target', 'تحقيق المستهدف', measured('sales.target.pct', 'نسبة تحقيق المستهدف', 100, LineKind.percent,
            hint: 'اكتب نسبة التحقيق في الربع (١٠٠ = المستهدف كامل). الدرجة = النسبة من ١٠٠.')),
        single('sales.customers', 'عدد العملاء المباع لهم', measured('sales.customers.count', 'عدد العملاء', 50, LineKind.bands,
            bands: const [ScoreBand(atLeast: 6, score: 50), ScoreBand(atLeast: 4, score: 25)],
            hint: '٦ عملاء أو أكثر = الدرجة كاملة، ٤ إلى ٥ = نصف الدرجة، أقل من ٤ = صفر.')),
        single('sales.items', 'عدد الأصناف المباعة', measured('sales.items.count', 'عدد الأصناف', 50, LineKind.bands,
            bands: const [ScoreBand(atLeast: 5, score: 50), ScoreBand(atLeast: 2, score: 25), ScoreBand(atLeast: 1, score: 10)],
            hint: '٥ أصناف أو أكثر = كاملة، ٢ إلى ٤ = ٢٥، صنف واحد = ١٠، ولا صنف = صفر.')),
        single('sales.classA', 'المبيعات لمجموعات كبرى أو عملاء Class A', fixed('sales.classA.flag', 'تحقق البند', 50,
            hint: 'الدرجة كاملة أو صفر.')),
        single('sales.turnkey', 'المبيعات تجهيز لعملاء turn key', fixed('sales.turnkey.flag', 'تحقق البند', 50,
            hint: 'الدرجة كاملة أو صفر.')),
      ]),
      ScoreSection(key: 'core', label: 'الكفاءات الأساسية', groups: [
        ScoreGroup(key: 'core.job', label: 'الإلمام بالوظيفة', lines: four('core.job', 5)),
        ScoreGroup(key: 'core.focus', label: 'التركيز والاهتمام بالعملاء', lines: four('core.focus', 5)),
        ScoreGroup(key: 'core.team', label: 'المساهمة في نجاح الفريق', lines: four('core.team', 5)),
        ScoreGroup(key: 'core.comm', label: 'مهارات التواصل', lines: four('core.comm', 5)),
        ScoreGroup(key: 'core.mastery', label: 'إتقان العمل', lines: four('core.mastery', 5)),
      ]),
      ScoreSection(key: 'personal', label: 'الكفاءات الشخصية', groups: [
        ScoreGroup(key: 'personal.discipline', label: 'الإنضباط والإلتزام بالمواعيد', lines: four('personal.discipline', 5)),
        ScoreGroup(key: 'personal.adapt', label: 'القدرة على التكيف والمرونة', lines: four('personal.adapt', 3, lastLine: 2)),
      ]),
      ScoreSection(key: 'functional', label: 'الكفاءات الوظيفية', groups: [
        ScoreGroup(key: 'functional.planning', label: 'التخطيط والتنظيم', lines: four('functional.planning', 10)),
        ScoreGroup(key: 'functional.conduct', label: 'السلوك المهني', lines: four('functional.conduct', 5)),
        ScoreGroup(key: 'functional.creativity', label: 'الإبداع', lines: [
          ScoreLine(key: 'functional.creativity.1', label: 'بند 1', max: 3),
          ScoreLine(key: 'functional.creativity.2', label: 'بند 2', max: 3),
          ScoreLine(key: 'functional.creativity.3', label: 'بند 3', max: 3),
        ]),
      ]),
    ]);
  }
}
