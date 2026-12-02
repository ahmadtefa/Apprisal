import 'package:flutter/material.dart';

import '../design.dart';
import '../models/evaluation.dart';
import '../models/settings.dart';
import '../ui.dart';

/// The end of an appraisal: the percentage large, the band, the section
/// breakdown as short bars, and the two signature lines.
class EvaluationSummary extends StatelessWidget {
  const EvaluationSummary({super.key, required this.evaluation, required this.settings});

  final Evaluation evaluation;
  final AppSettings settings;

  String get _verdict {
    switch (evaluation.rating(settings.ratings)) {
      case 'ممتاز':
        return 'أداء يستاهل التقدير، والأرقام واضحة في كل بند.';
      case 'جيد':
        return 'أداء كويس فوق المتوسط، وفيه بنود تحتاج شغل بسيط.';
      case 'متوسط':
        return 'أداء متوسط، ومحتاج خطة واضحة للربع الجاي.';
      default:
        return 'النتيجة أقل من المطلوب، ولازم مراجعة مع المندوب قبل الربع الجاي.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rating = evaluation.rating(settings.ratings);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(T.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('الملخص', style: Theme.of(context).textTheme.titleSmall),
                const Spacer(),
                RatingBadge(label: rating),
              ],
            ),
            const SizedBox(height: T.s3),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  fmtPercent(evaluation.percent),
                  style: TextStyle(fontSize: 44, fontWeight: FontWeight.w700, color: scheme.primary, height: 1),
                ),
                const SizedBox(width: T.s3),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '${evaluation.managerTotal} / ${evaluation.maxTotal}',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: T.s3),
            for (final s in evaluation.template.sections) ...[
              Row(
                children: [
                  SizedBox(
                    width: 120,
                    child: Text(s.label, style: Theme.of(context).textTheme.labelMedium),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: s.max == 0 ? 0 : (evaluation.sectionManager(s) / s.max).clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: scheme.outlineVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: T.s2),
                  SizedBox(
                    width: 46,
                    child: Text(
                      fmtPercent(evaluation.sectionPercent(s)),
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: T.s2),
            ],
            const SizedBox(height: T.s1),
            Text(_verdict, style: Theme.of(context).textTheme.bodyMedium),
            const Divider(height: T.s5),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('توقيع المدير المباشر', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                      const SizedBox(height: T.s2),
                      Container(height: 1, color: scheme.outlineVariant),
                      const SizedBox(height: T.s1),
                      Text(
                        evaluation.managerName.isEmpty ? '—' : evaluation.managerName,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Text(
                        evaluation.managerSignedAt == null ? '' : fmtDay(evaluation.managerSignedAt!),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: T.s5),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('توقيع المندوب', style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                      const SizedBox(height: T.s2),
                      Container(height: 1, color: scheme.outlineVariant),
                      const SizedBox(height: T.s1),
                      Text(
                        evaluation.employeeSignature.isEmpty ? '—' : evaluation.employeeSignature,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Text(
                        evaluation.employeeSignedAt == null ? '' : fmtDay(evaluation.employeeSignedAt!),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
