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
            label: const Text('مندوب جديد'),
          ),
          body: all.isEmpty
              ? const _Empty(message: 'مفيش مندوبين لسه. ابدأ بإضافة أول مندوب من الزر تحت.')
              : ListView(
                  padding: const EdgeInsets.only(bottom: 96, top: 8),
                  children: [
                    if (active.isNotEmpty) ...[
                      const _SectionTitle('المندوبون النشطون'),
                      for (final e in active) _EmployeeTile(store: store, employee: e, onEdit: () => _edit(context, e)),
                    ],
                    if (inactive.isNotEmpty) ...[
                      const _SectionTitle('موقوفون'),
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
        title: Text(employee == null ? 'مندوب جديد' : 'تعديل المندوب'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'الاسم'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: region,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'المنطقة'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: department,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'القسم'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty) {
                toast(ctx, 'اكتب اسم المندوب الأول.', error: true);
                return;
              }
              Navigator.pop(ctx, true);
            },
            child: const Text('حفظ'),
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
    if (context.mounted) toast(context, employee == null ? 'اتضاف المندوب.' : 'اتحفظت التعديلات.');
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
          child: Text(employee.name.isEmpty ? '؟' : employee.name.characters.first),
        ),
        title: Text(employee.name, textDirection: TextDirection.rtl),
        subtitle: Text(
          [
            if (employee.region.isNotEmpty) employee.region,
            if (employee.department.isNotEmpty) employee.department,
            '${evaluations.length} تقييم، $signed موقَّع',
            if (employee.pin.isLocked(DateTime.now())) context.t('pin.status.locked') else if (employee.pin.isSet) context.t('pin.status.set') else context.t('pin.status.none'),
            if (employee.pin.failedTotal > 0) fill(context.t('pin.failed'), {'n': '${employee.pin.failedTotal}'}),
          ].join(' · '),
          textDirection: TextDirection.rtl,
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
                  title: 'إيقاف المندوب',
                  body: '${employee.name} هيتوقف عن الظهور في قوائم التقييم الجديدة، وتقييماته القديمة هتفضل زي ما هي. مش بيتحذف.',
                  ok: 'إيقاف',
                  danger: true,
                );
                if (!ok) return;
              }
              await store.setEmployeeActive(employee, !employee.active);
            }
          },
          itemBuilder: (ctx) => [
            const PopupMenuItem(value: 'edit', child: Text('تعديل')),
            const PopupMenuItem(value: 'history', child: Text('سجل التقييمات')),
            PopupMenuItem(value: 'pin', child: Text(employee.pin.isSet ? context.t('pin.change') : context.t('pin.set'))),
            if (employee.pin.isLocked(DateTime.now())) PopupMenuItem(value: 'unlock', child: Text(context.t('pin.unlock'))),
            PopupMenuItem(value: 'active', child: Text(employee.active ? 'إيقاف' : 'تنشيط')),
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
          child: Text(message, textAlign: TextAlign.center, textDirection: TextDirection.rtl),
        ),
      );
}
