import '../models/settings.dart';
import '../models/template.dart';

/// The score of one line, always computed, never typed for a measured line.
///
/// [typed] is the score someone entered on a [LineKind.score] line, [input] the
/// measured number on a percent or bands line, and [flag] the yes/no answer on a
/// toggle line. Every result is inside 0..line.max.
int scoreForLine(ScoreLine line, {int? typed, num? input, num? target, bool? flag}) {
  switch (line.kind) {
    case LineKind.score:
      final v = typed ?? 0;
      if (v < 0) return 0;
      if (v > line.max) return line.max;
      return v;
    case LineKind.percent:
      var pct = (input ?? 0).toDouble();
      if (pct.isNaN) pct = 0;
      // A target turns the figure into the share of it that was reached.
      if (target != null && target > 0) pct = pct * 100 / target;
      if (pct < 0) pct = 0;
      if (pct > 100) pct = 100;
      final score = (line.max * pct / 100).round();
      if (score < 0) return 0;
      if (score > line.max) return line.max;
      return score;
    case LineKind.bands:
      final count = (input ?? 0).toDouble();
      final bands = List<ScoreBand>.from(line.bands)..sort((a, b) => b.atLeast.compareTo(a.atLeast));
      for (final b in bands) {
        if (count >= b.atLeast) {
          final s = b.score;
          if (s < 0) return 0;
          if (s > line.max) return line.max;
          return s;
        }
      }
      return 0;
    case LineKind.toggle:
      return flag == true ? line.max : 0;
  }
}

/// The band a percentage falls in. [bands] are checked from the highest
/// [RatingBand.minPercent] down, so the exact boundaries (95, 85, 75) belong to
/// the higher rating.
String ratingFor(num percent, List<RatingBand> bands) {
  final sorted = List<RatingBand>.from(bands)..sort((a, b) => b.minPercent.compareTo(a.minPercent));
  for (final b in sorted) {
    if (percent >= b.minPercent) return b.label;
  }
  return '';
}
