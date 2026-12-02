import 'package:flutter/material.dart';
import '../i18n.dart';

import '../data/store.dart';
import '../design.dart';
import '../models/employee.dart';
import '../ui.dart';
import 'evaluation_screen.dart';

/// The home of the app: every rep with his last score and band, and the quarter
/// being worked on.
class EvaluationsScreen extends StatelessWidget {
  const EvaluationsScreen({
    super.key,
    required this.store,
    required this.year,
    required this.quarter,
    required this.onPeriodChanged,
  });

  final Store store;
  final int year;
  final int quarter;
  final void Function(int year, int quarter) onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final reps = store.employees.where((e) => e.active).toList();
        final done = reps.where((e) => store.evaluationFor(e.id, year, quarter)?.isSigned ?? false).length;
        return Column(
          children: [
            _PeriodBar(
              year: year,
              quarter: quarter,
              onChanged: onPeriodChanged,
              summary: fill(context.t('evals.summary'), {'n': '${reps.length}', 'd': '$done', 'q': quarterName(context, quarter)}),
            ),
            Expanded(
              child: reps.isEmpty
                  ? EmptyState(
                      icon: Icons.groups_outlined,
                      title: context.t('evals.startTitle'),
                      body: context.t('evals.startBody'),
                      action: FilledButton.icon(
                        onPressed: () => DefaultTabController.of(context).animateTo(1),
                        icon: const Icon(Icons.person_add_alt_1),
                        label: Text(context.t('evals.reps')),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(top: T.s2, bottom: T.s6),
                      itemCount: reps.length,
                      itemBuilder: (context, i) => _RepCard(store: store, employee: reps[i], year: year, quarter: quarter),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _PeriodBar extends StatelessWidget {
  const _PeriodBar({required this.year, required this.quarter, required this.onChanged, required this.summary});

  final int year;
  final int quarter;
  final void Function(int year, int quarter) onChanged;
  final String summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(T.s4, T.s2, T.s4, T.s3),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: context.t('evals.prevYear'),
                onPressed: () => onChanged(year - 1, quarter),
                icon: const Icon(Icons.chevron_right),
              ),
              Text('$year', style: Theme.of(context).textTheme.titleMedium),
              IconButton(
                tooltip: context.t('evals.nextYear'),
                onPressed: () => onChanged(year + 1, quarter),
                icon: const Icon(Icons.chevron_left),
              ),
              const SizedBox(width: T.s3),
              Expanded(
                child: Wrap(
                  spacing: T.s2,
                  children: [
                    for (var q = 1; q <= 4; q++)
                      ChoiceChip(
                        label: Text('Q$q'),
                        selected: quarter == q,
                        onSelected: (_) => onChanged(year, q),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: T.s1),
          Text(summary, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _RepCard extends StatelessWidget {
  const _RepCard({required this.store, required this.employee, required this.year, required this.quarter});

  final Store store;
  final Employee employee;
  final int year;
  final int quarter;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = store.evaluationFor(employee.id, year, quarter);
    final history = store.data.evaluationsOf(employee.id);
    final last = current ?? (history.isEmpty ? null : history.first);
    final rating = last == null ? '' : last.rating(store.settings.ratings);
    final signed = current?.isSigned ?? false;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(T.rMd),
        onTap: () async {
          final e = await store.ensureEvaluation(employee, year, quarter);
          if (!context.mounted) return;
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => EvaluationScreen(store: store, evaluation: e)));
        },
        child: Padding(
          padding: const EdgeInsets.all(T.s3),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: scheme.primaryContainer,
                child: Text(
                  employee.name.isEmpty ? '?' : employee.name.characters.first,
                  style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: T.s3),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(employee.name, style: Theme.of(context).textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (employee.region.isNotEmpty) employee.region,
                        if (employee.department.isNotEmpty) employee.department,
                        if (current == null && last != null) fill(context.t('evals.last'), {'q': quarterLabelOf(context, last.quarter, last.year)}),
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: T.s2),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (last != null) ...[
                    Text('${last.managerTotal} / ${last.maxTotal}', style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 4),
                    RatingBadge(label: rating, dense: true),
                  ] else
                    Text('—', style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    current == null ? context.t('evals.notStarted') : (signed ? context.t('common.signed') : context.t('common.draft')),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: signed ? scheme.primary : scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
              const SizedBox(width: T.s2),
              Icon(Icons.chevron_left, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
