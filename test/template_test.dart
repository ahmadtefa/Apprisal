import 'dart:convert';

import 'package:apprisal/models/settings.dart';
import 'package:apprisal/models/template.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a rename keeps the line key, so old evaluations still find their scores', () {
    final line = ScoreLine(key: 'core.job.1', label: 'بند 1', max: 5);
    final renamed = line.copyWith(label: 'الالتزام بتعليمات السلامة');
    expect(renamed.key, 'core.job.1');
    expect(renamed.label, 'الالتزام بتعليمات السلامة');
    expect(renamed.max, 5);
  });

  test('the template survives a save and a load unchanged', () {
    final template = ScoreTemplate.standard();
    final back = ScoreTemplate.fromJson(jsonDecode(jsonEncode(template.toJson())) as Map<String, dynamic>);
    expect(back.total, template.total);
    expect(back.allLines.length, template.allLines.length);
    expect(back.line('sales.customers.count')!.bands.map((b) => b.score).toList(), [50, 25]);
    expect(back.line('sales.customers.count')!.kind, LineKind.bands);
  });

  test('the settings survive a save and a load, including the rating bands', () {
    final settings = AppSettings.defaults();
    settings.allowReopen = true;
    settings.reopenPinHash = 'abc';
    settings.managerName = 'أحمد';
    final back = AppSettings.fromJson(jsonDecode(jsonEncode(settings.toJson())) as Map<String, dynamic>);
    expect(back.allowReopen, isTrue);
    expect(back.reopenPinHash, 'abc');
    expect(back.managerName, 'أحمد');
    expect(back.ratings.map((r) => r.label).toList(), ['ممتاز', 'جيد', 'متوسط', 'ضعيف']);
    expect(back.template.total, 500);
  });

  test('a re-cut weight changes the full mark', () {
    final template = ScoreTemplate.standard();
    final sales = template.sections.firstWhere((s) => s.key == 'sales');
    final target = sales.groups.firstWhere((g) => g.key == 'sales.target');
    final lighter = ScoreGroup(key: target.key, label: target.label, lines: [target.lines.first.copyWith(max: 60)]);
    final changed = ScoreTemplate(sections: [
      sales.copyWith(groups: [
        for (final g in sales.groups) if (g.key == 'sales.target') lighter else g,
      ]),
      ...template.sections.where((s) => s.key != 'sales'),
    ]);
    expect(changed.total, 460);
  });
}
