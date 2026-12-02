import 'package:apprisal/models/evaluation.dart';
import 'package:apprisal/models/settings.dart';
import 'package:apprisal/models/template.dart';
import 'package:apprisal/scoring/scoring.dart';
import 'package:flutter_test/flutter_test.dart' hide Evaluation;

/// An evaluation whose manager total is exactly [score] out of 500.
///
/// The measured sales lines are filled first with the biggest band that fits,
/// then the typed lines take the rest, so every whole number from 0 to 500 can
/// be built and the boundaries can be tested exactly.
Evaluation scored(int score) {
  final template = ScoreTemplate.standard();
  final e = Evaluation(
    id: 'e',
    employeeId: 'p',
    employeeName: 'سامي',
    region: 'الجيزة',
    department: 'المبيعات',
    year: 2026,
    quarter: 1,
    template: template,
    createdAt: DateTime(2026, 1, 5),
    updatedAt: DateTime(2026, 1, 5),
  );
  var left = score;

  for (final line in template.allLines) {
    if (left <= 0) break;
    if (line.kind == LineKind.percent) {
      final v = left >= line.max ? line.max : left;
      e.entry(line.key).input = v;
      left -= v;
    } else if (line.kind == LineKind.bands) {
      final bands = List<ScoreBand>.from(line.bands)..sort((a, b) => b.score.compareTo(a.score));
      for (final b in bands) {
        if (b.score <= left) {
          e.entry(line.key).input = b.atLeast;
          left -= b.score;
          break;
        }
      }
    } else if (line.kind == LineKind.toggle) {
      if (line.max <= left) {
        e.entry(line.key).flag = true;
        left -= line.max;
      } else {
        e.entry(line.key).flag = false;
      }
    } else {
      final v = left >= line.max ? line.max : left;
      e.entry(line.key).manager = v;
      left -= v;
    }
  }
  expect(left, 0, reason: 'the template must be able to hold the whole score');
  expect(e.managerTotal, score);
  return e;
}

void main() {
  final bands = AppSettings.standardRatings();

  test('the boundaries belong to the higher rating', () {
    expect(scored(500).percent, 100);
    expect(ratingFor(scored(475).percent, bands), 'ممتاز', reason: '95.0 is exactly the ممتاز floor');
    expect(ratingFor(scored(474).percent, bands), 'جيد', reason: '94.8 is جيد');
    expect(ratingFor(scored(425).percent, bands), 'جيد', reason: '85.0 is exactly the جيد floor');
    expect(ratingFor(scored(424).percent, bands), 'متوسط', reason: '84.8 is متوسط');
    expect(ratingFor(scored(375).percent, bands), 'متوسط', reason: '75.0 is exactly the متوسط floor');
    expect(ratingFor(scored(374).percent, bands), 'ضعيف', reason: '74.8 is ضعيف');
    expect(ratingFor(scored(0).percent, bands), 'ضعيف');
  });

  test('the percentages are score over 500', () {
    expect(scored(475).percent, closeTo(95, 0.0001));
    expect(scored(250).percent, closeTo(50, 0.0001));
    expect(scored(300).percent, closeTo(60, 0.0001));
  });

  test('the ratings can be re-cut in settings without a code change', () {
    const custom = [RatingBand(minPercent: 90, label: 'ممتاز'), RatingBand(minPercent: 0, label: 'يحتاج تحسين')];
    expect(ratingFor(92, custom), 'ممتاز');
    expect(ratingFor(89, custom), 'يحتاج تحسين');
  });
}
