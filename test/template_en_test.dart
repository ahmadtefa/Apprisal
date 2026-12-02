import 'package:apprisal/models/template.dart';
import 'package:apprisal/template_en.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every built-in section, group, line and hint has an English name', () {
    final t = ScoreTemplate.standard();
    final missing = <String>[];
    void need(String s) {
      if (s.isNotEmpty && !templateEn.containsKey(s)) missing.add(s);
    }

    for (final s in t.sections) {
      need(s.label);
      for (final g in s.groups) {
        need(g.label);
        for (final l in g.lines) {
          need(l.label);
          need(l.hint);
        }
      }
    }
    expect(missing, isEmpty);
  });

  test('English names contain no Arabic letters', () {
    final arabic = RegExp('[\u0600-\u06ff]');
    expect(templateEn.values.where(arabic.hasMatch), isEmpty);
  });
}
