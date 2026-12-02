import 'package:flutter/material.dart';


import '../alerts/alerts.dart';
import '../data/store.dart';
import '../design.dart';
import '../export/files.dart';
import '../export/xlsx_export.dart';
import '../i18n.dart';
import '../pdf/ranking_pdf.dart';
import '../models/evaluation.dart';
import '../ui.dart';
import 'evaluation_screen.dart';

/// Every rep of the quarter, best manager score first.
class RankingScreen extends StatelessWidget {
  const RankingScreen({super.key, required this.store, required this.year, required this.quarter});

  final Store store;
  final int year;
  final int quarter;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = store.data.evaluationsForQuarter(year, quarter);
        if (list.isEmpty) {
          return EmptyState(
            icon: Icons.leaderboard_outlined,
            title: 'مفيش تقييمات في الربع ده',
            body: 'ابدأ تقييم مندوب من تبويب «التقييمات»، والترتيب هيتحسب لوحده.',
            action: FilledButton.icon(
              onPressed: () => DefaultTabController.of(context).animateTo(0),
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('التقييمات'),
            ),
          );
        }
        final best = list.first.managerTotal == 0 ? 1 : list.first.managerTotal;
        final ranks = competitionRanks([for (final e in list) e.managerTotal]);
        return ListView(
          padding: const EdgeInsets.only(top: T.s3, bottom: T.s6),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s4, 0, T.s4, T.s2),
              child: Row(
                children: [
                  Expanded(child: Text(fill(context.t('rank.heading'), {'q': quarterName(context, quarter), 'y': '$year'}), style: Theme.of(context).textTheme.titleMedium)),
                  if (store.isManager) TextButton.icon(
                    key: const Key('ranking-export-pdf'),
                    onPressed: () => _export(context, list, 'pdf'),
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: Text(context.t('ranking.exportPdf')),
                  ),
                  if (store.isManager) TextButton.icon(
                    key: const Key('ranking-export-xlsx'),
                    onPressed: () => _export(context, list, 'xlsx'),
                    icon: const Icon(Icons.table_chart_outlined),
                    label: Text(context.t('ranking.exportXlsx')),
                  ),
                ],
              ),
            ),
            for (var i = 0; i < list.length; i++)
              if (store.isManager || list[i].employeeId == store.session?.repId) _row(context, list[i], ranks[i], best),
            if (store.isManager)
              for (final name in _unrated(list))
              Card(
                child: ListTile(
                  leading: const CircleAvatar(child: Text('-')),
                  title: Text(name),
                  trailing: Text(context.t('ranking.unrated')),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Active reps with no evaluation in this quarter.
  List<String> _unrated(List<Evaluation> list) {
    final rated = {for (final e in list) e.employeeId};
    return [for (final e in store.employees) if (e.active && !rated.contains(e.id)) e.name];
  }

  Future<void> _export(BuildContext context, List<Evaluation> list, String kind) async {
    final messenger = ScaffoldMessenger.of(context);
    final lang = context.lang;
    final ok = context.t('ranking.saved');
    final failed = context.t('ranking.exportFailed');
    try {
      final base = 'ranking_${year}_Q$quarter';
      final unrated = _unrated(list);
      final saved = kind == 'pdf'
          ? await saveBytes('$base.pdf', await buildRankingPdf(list, store.settings, year: year, quarter: quarter, unrated: unrated, lang: lang), allowedExtensions: ['pdf'])
          : await saveBytes('$base.xlsx', buildRankingXlsx(list, store.settings, unrated: unrated), allowedExtensions: ['xlsx']);
      if (saved != null) messenger.showSnackBar(SnackBar(content: Text(ok)));
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  Widget _row(BuildContext context, Evaluation e, int position, int best) {
    final scheme = Theme.of(context).colorScheme;
    final rating = e.rating(store.settings.ratings);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(T.rMd),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => EvaluationScreen(store: store, evaluation: e)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(T.s3),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: position == 1 ? scheme.primary : scheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(T.rSm),
                ),
                child: Text(
                  '$position',
                  style: TextStyle(fontWeight: FontWeight.w700, color: position == 1 ? scheme.onPrimary : scheme.onSurfaceVariant),
                ),
              ),
              const SizedBox(width: T.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.employeeName, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (e.managerTotal / best).clamp(0.0, 1.0),
                        minHeight: 6,
                        backgroundColor: scheme.outlineVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: T.s3),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${e.managerTotal}', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 4),
                  RatingBadge(label: rating, dense: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
