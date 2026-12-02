import 'package:flutter/material.dart';

import '../data/store.dart';
import '../i18n.dart';
import '../models/employee.dart';
import '../ui.dart';
import 'history_screen.dart';
import 'pin_dialogs.dart';

class EmployeesScreen extends StatelessWidget {
  const EmployeesScreen({super.key, required this.store});

  final Store store;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final all = store.employees;
        final active = all.where((e) => e.active).toList();
        final inactive = all.where((e) => !e.active).toList();
        return Scaffold(
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _edit(context, null),
            icon: const Icon(Icons.person_add_alt_1),
            label: Text(context.t('emp.new')),
          ),
          body: all.isEmpty
              ? _Empty(message: context.t('emp.empty'))
              : ListView(
                  padding: const EdgeInsets.only(bottom: 96, top: 8),
                  children: [
                    if (active.isNotEmpty) ...[
                      _SectionTitle(context.t('emp.active')),
                      for (final e in active) _EmployeeTile(store: store, employee: e, onEdit: () => _edit(context, e)),
                    ],
                    if (inactive.isNotEmpty) ...[
                      _SectionTitle(context.t('emp.inactive')),
                      for (final e in inactive) _EmployeeTile(store: store, employee: e, onEdit: () => _edit(context, e)),
                    ],
                  ],
                ),
        );
      },
    );
  }

  Future<void> _edit(BuildContext context, Employee? employee) async {
    final name = TextEditingController(text: employee?.name ?? '');
    final region = TextEditingController(text: employee?.region ?? '');
    final department = TextEditingController(text: employee?.department ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(employee == null ? context.t('emp.new') : context.t('emp.edit')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              
              decoration: InputDecoration(labelText: context.t('emp.name')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: region,
              
              decoration: InputDecoration(labelText: context.t('emp.region')),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: department,
              
              decoration: InputDecoration(labelText: context.t('emp.dept')),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(context.t('common.cancel'))),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty) {
                toast(ctx, context.t('emp.nameRequired'), error: true);
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: Text(context.t('common.save')),
          ),
        ],
      ),
    );
    if (saved != true) return;
    if (employee == null) {
      await store.addEmployee(name: name.text, region: region.text, department: department.text);
    } else {
      employee
        ..name = name.text.trim()
        ..region = region.text.trim()
        ..department = department.text.trim();
      await store.updateEmployee(employee);
    }
    if (context.mounted) toast(context, employee == null ? context.t('emp.added') : context.t('emp.saved'));
  }
}

class _EmployeeTile extends StatelessWidget {
  const _EmployeeTile({required this.store, required this.employee, required this.onEdit});

  final Store store;
  final Employee employee;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final evaluations = store.data.evaluationsOf(employee.id);
    final signed = evaluations.where((e) => e.isSigned).length;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: employee.active ? Theme.of(context).colorScheme.primaryContainer : Theme.of(context).colorScheme.surfaceContainerHighest,
          child: Text(employee.name.isEmpty ? '?' : employee.name.characters.first),
        ),
        title: Text(employee.name),
        subtitle: Text(
          [
            if (employee.region.isNotEmpty) employee.region,
            if (employee.department.isNotEmpty) employee.department,
            fill(context.t('emp.counts'), {'n': '${evaluations.length}', 's': '$signed'}),
            if (employee.pin.isLocked(DateTime.now())) context.t('pin.status.locked') else if (employee.pin.isSet) context.t('pin.status.set') else context.t('pin.status.none'),
            if (employee.pin.failedTotal > 0) fill(context.t('pin.failed'), {'n': '${employee.pin.failedTotal}'}),
          ].join(' · '),
          
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'edit') {
              onEdit();
            } else if (v == 'history') {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => HistoryScreen(store: store, employee: employee)));
            } else if (v == 'pin') {
              await askNewPin(context, store, repId: employee.id, title: '${context.t('pin.set')}: ${employee.name}');
            } else if (v == 'unlock') {
              await store.unlockRep(employee.id);
              if (context.mounted) toast(context, context.t('pin.unlocked'));
            } else if (v == 'active') {
              if (employee.active) {
                final ok = await confirm(
                  context,
                  title: context.t('emp.deactivateTitle'),
                  body: fill(context.t('emp.deactivateBody'), {'name': employee.name}),
                  ok: context.t('emp.deactivate'),
                  danger: true,
                );
                if (!ok) return;
              }
              await store.setEmployeeActive(employee, !employee.active);
            }
          },
          itemBuilder: (ctx) => [
            PopupMenuItem(value: 'edit', child: Text(context.t('emp.editItem'))),
            PopupMenuItem(value: 'history', child: Text(context.t('emp.history'))),
            PopupMenuItem(value: 'pin', child: Text(employee.pin.isSet ? context.t('pin.change') : context.t('pin.set'))),
            if (employee.pin.isLocked(DateTime.now())) PopupMenuItem(value: 'unlock', child: Text(context.t('pin.unlock'))),
            PopupMenuItem(value: 'active', child: Text(employee.active ? context.t('emp.deactivate') : context.t('emp.activate'))),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );
}

class _Empty extends StatelessWidget {
  const _Empty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(message, textAlign: TextAlign.center),
        ),
      );
}
