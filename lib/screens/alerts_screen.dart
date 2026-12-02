import 'package:flutter/material.dart';

import '../alerts/alerts.dart';
import '../data/store.dart';
import '../design.dart';
import '../i18n.dart';
import '../ui.dart';

/// Offers waiting too long and accounts nobody has visited, worst first, with
/// the day limits the manager can change.
class AlertsScreen extends StatelessWidget {
  const AlertsScreen({super.key, required this.store, this.repId});

  final Store store;

  /// Set to show one rep's alerts only.
  final String? repId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final rules = store.settings.alertRules;
        final alerts = buildAlerts(store.data.sheets, rules, DateTime.now(), repId: repId);
        final scheme = Theme.of(context).colorScheme;
        return ListView(
          padding: const EdgeInsets.only(top: T.s3, bottom: T.s6),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(T.s4, 0, T.s4, T.s2),
              child: Row(
                children: [
                  Expanded(child: Text(fill(context.t('alerts.total'), {'n': '${alerts.length}'}), style: Theme.of(context).textTheme.titleMedium)),
                  if (repId == null)
                    TextButton.icon(
                      onPressed: () => _editLimits(context, rules),
                      icon: const Icon(Icons.tune),
                      label: Text(context.t('alerts.limits')),
                    ),
                ],
              ),
            ),
            if (alerts.isEmpty)
              Padding(padding: const EdgeInsets.all(T.s5), child: Center(child: Text(context.t('alerts.none'))))
            else
              for (final a in alerts)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: a.level == 3 ? scheme.errorContainer : scheme.surfaceContainerHighest,
                      child: Text('${a.level}'),
                    ),
                    title: Text(a.title),
                    subtitle: Text(_message(context, a)),
                    trailing: Text(fill(context.t('alerts.level'), {'n': '${a.level}'})),
                  ),
                ),
          ],
        );
      },
    );
  }

  String _message(BuildContext context, AlertItem a) {
    if (a.days == null) return context.t('alerts.neverVisited');
    final key = a.kind == AlertKind.staleOffer ? 'alerts.offer' : 'alerts.account';
    return fill(context.t(key), {'days': '${a.days}'});
  }

  Future<void> _editLimits(BuildContext context, AlertRules rules) async {
    final offer = TextEditingController(text: rules.offerDays.join(', '));
    final account = TextEditingController(text: rules.accountDays.join(', '));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.t('alerts.limits')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: offer, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('alerts.offerLimits'))),
            const SizedBox(height: T.s3),
            TextField(controller: account, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: context.t('alerts.accountLimits'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(context.t('common.cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(context.t('common.save'))),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    List<int>? parse(String text) {
      final parts = text.split(RegExp(r'[,،\s]+')).where((e) => e.isNotEmpty).toList();
      final out = <int>[];
      for (final p in parts) {
        final n = int.tryParse(p);
        if (n == null) return null;
        out.add(n);
      }
      return out;
    }

    final o = parse(offer.text);
    final a = parse(account.text);
    if (o == null || a == null) {
      toast(context, context.t('alerts.err.number'), error: true);
      return;
    }
    final err = await store.saveAlertRules(AlertRules(offerDays: o, accountDays: a));
    if (!context.mounted) return;
    toast(context, err == null ? context.t('alerts.saved') : context.t('alerts.err.$err'), error: err != null);
  }
}
