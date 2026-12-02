import 'package:flutter/material.dart';
import '../i18n.dart';

import '../data/store.dart';
import '../design.dart';
import '../models/employee.dart';
import '../ui.dart';
import 'evaluation_screen.dart';
import 'summary_card.dart';

/// One rep across quarters: every appraisal, and the score trend.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key, required this.store, required this.employee});

  final Store store;
  final Employee employee;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(fill(context.t('history.title'), {'name': employee.name}))),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final list = store.data.evaluationsOf(employee.id);
          if (list.isEmpty) {
            return const EmptyState(
              icon: Icons.history,
              title: context.t('hist.empty'),
              body: context.t('hist.emptyBody'),
            );
          }
          final ascending = list.reversed.toList();
          return ListView(
            padding: const EdgeInsets.only(top: T.s3, bottom: T.s6),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(T.s4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.t('hist.trend'), style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: T.s3),
                      SizedBox(
                        height: 130,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final e in ascending)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: T.s1),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      Text(fmtPercent(e.percent), style: Theme.of(context).textTheme.labelSmall),
                                      const SizedBox(height: T.s1),
                                      Container(
                                        height: e.percent.clamp(0, 100) * 0.7,
                                        decoration: BoxDecoration(
                                          color: Theme.of(context).colorScheme.primary,
                                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                                        ),
                                      ),
                                      const SizedBox(height: T.s1),
                                      Text('Q${e.quarter}', style: Theme.of(context).textTheme.labelSmall),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              for (final e in list)
                Card(
                  child: ListTile(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => EvaluationScreen(store: store, evaluation: e)),
                    ),
                    title: Text(quarterLabelOf(context, e.quarter, e.year)),
                    subtitle: Text(e.isSigned ? context.t('common.signed') : context.t('common.draft')),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${e.managerTotal} / ${e.maxTotal}', style: Theme.of(context).textTheme.labelLarge),
                        const SizedBox(width: T.s2),
                        RatingBadge(label: e.rating(store.settings.ratings), dense: true),
                      ],
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(T.s2),
                child: EvaluationSummary(evaluation: list.first, settings: store.settings),
              ),
            ],
          );
        },
      ),
    );
  }
}
