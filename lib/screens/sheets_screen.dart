import 'package:flutter/material.dart';

import '../data/sheets_ops.dart';
import '../data/store.dart';
import '../design.dart';
import '../export/files.dart';
import '../export/sheet_export.dart';
import '../ids.dart';
import '../models/employee.dart';
import '../models/sheets.dart';
import '../ui.dart';
import 'exchange_dialogs.dart';

/// The rep's three sheets inside the app: the visit plan and daily report, the
/// coverage list and the sales funnel, with the drop-down lists the manager owns.
class SheetsScreen extends StatefulWidget {
  const SheetsScreen({super.key, required this.store});

  final Store store;

  @override
  State<SheetsScreen> createState() => _SheetsScreenState();
}

class _SheetsScreenState extends State<SheetsScreen> {
  String? _repId;
  int _year = DateTime.now().year;

  Store get store => widget.store;

  Employee? get _rep {
    final reps = store.employees.where((e) => e.active).toList();
    if (reps.isEmpty) return null;
    for (final e in reps) {
      if (e.id == _repId) return e;
    }
    return reps.first;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final reps = store.employees.where((e) => e.active).toList();
        final rep = _rep;
        if (rep == null) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(T.s5),
              child: Text('ابدأ بإضافة مندوب من تبويب المندوبين، وبعدها تظهر شيتاته هنا.', textDirection: TextDirection.rtl),
            ),
          );
        }
        return DefaultTabController(
          length: 4,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(T.s4, T.s3, T.s4, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: const Key('sheets-rep'),
                        initialValue: rep.id,
                        decoration: const InputDecoration(labelText: 'المندوب'),
                        items: [for (final e in reps) DropdownMenuItem(value: e.id, child: Text(e.name))],
                        onChanged: (v) => setState(() => _repId = v),
                      ),
                    ),
                    const SizedBox(width: T.s3),
                    PopupMenuButton<String>(
                      key: const Key('exchange-menu'),
                      icon: const Icon(Icons.swap_horiz),
                      tooltip: 'ملف للمدير',
                      onSelected: (v) {
                        if (v == 'send') sendExchangeFile(context, store, rep);
                        if (v == 'backup') sendExchangeFile(context, store, rep, backup: true);
                        if (v == 'upload') uploadExchangeFile(context, store);
                        if (v == 'legacy') uploadLegacyFile(context, store, rep);
                      },
                      itemBuilder: (_) => const [
                        PopupMenuItem(value: 'send', child: Text('تصدير ملف للمدير (xlsx)')),
                        PopupMenuItem(value: 'backup', child: Text('نسخة احتياطية كاملة (xlsx)')),
                        PopupMenuItem(value: 'upload', child: Text('رفع ملف مندوب')),
                        PopupMenuItem(value: 'legacy', child: Text('استيراد شيتات Excel الأصلية لهذا المندوب')),
                      ],
                    ),
                    const SizedBox(width: T.s3),
                    SizedBox(
                      width: 110,
                      child: DropdownButtonFormField<int>(
                        key: const Key('sheets-year'),
                        initialValue: _year,
                        decoration: const InputDecoration(labelText: 'السنة'),
                        items: [for (var y = DateTime.now().year - 2; y <= DateTime.now().year + 1; y++) DropdownMenuItem(value: y, child: Text('$y'))],
                        onChanged: (v) => setState(() => _year = v ?? _year),
                      ),
                    ),
                  ],
                ),
              ),
              const TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [Tab(text: 'الخطة والتقرير'), Tab(text: 'التغطية'), Tab(text: 'الفرص'), Tab(text: 'القوائم')],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    _VisitsTab(store: store, rep: rep, year: _year),
                    _CoverageTab(store: store, rep: rep, year: _year),
                    _FunnelTab(store: store, rep: rep, year: _year),
                    _ListsTab(store: store),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<void> _export(BuildContext context, SheetTable table, Employee rep, String period, String kind) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final base = '${safeName(table.name)}_${safeName(rep.name)}_$period';
    final saved = kind == 'pdf'
        ? await saveBytes('$base.pdf', await tablePdf(table, repName: rep.name, period: period), allowedExtensions: ['pdf'])
        : await saveBytes('$base.xlsx', tableXlsx(table), allowedExtensions: ['xlsx']);
    if (saved != null) messenger.showSnackBar(const SnackBar(content: Text('تم حفظ الملف.')));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('تعذر تصدير الملف. جرّب مرة ثانية.')));
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.addKey, required this.addLabel, required this.onAdd, required this.onExport});

  final Key addKey;
  final String addLabel;
  final VoidCallback onAdd;
  final ValueChanged<String> onExport;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(T.s3),
      child: Row(
        children: [
          FilledButton.icon(key: addKey, onPressed: onAdd, icon: const Icon(Icons.add), label: Text(addLabel)),
          const SizedBox(width: T.s3),
          PopupMenuButton<String>(
            tooltip: 'تصدير',
            onSelected: onExport,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'pdf', child: Text('تصدير PDF')),
              PopupMenuItem(value: 'xlsx', child: Text('تصدير Excel')),
            ],
            child: const Padding(padding: EdgeInsets.all(T.s2), child: Row(children: [Icon(Icons.ios_share), SizedBox(width: 6), Text('تصدير')])),
          ),
        ],
      ),
    );
  }
}

/// A drop-down over a list. A value no longer in the list is still shown, never lost.
class _Pick extends StatelessWidget {
  const _Pick({required this.label, required this.value, required this.items, required this.onChanged, this.itemKey});

  final String label;
  final String value;
  final List<String> items;
  final ValueChanged<String> onChanged;
  final Key? itemKey;

  @override
  Widget build(BuildContext context) {
    final all = <String>{'', ...items, if (value.isNotEmpty) value}.toList();
    return DropdownButtonFormField<String>(
      key: itemKey,
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [for (final v in all) DropdownMenuItem(value: v, child: Text(v.isEmpty ? '-' : v, overflow: TextOverflow.ellipsis))],
      onChanged: (v) => onChanged(v ?? ''),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.value, required this.onChanged, this.itemKey});

  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final Key? itemKey;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: itemKey,
      onTap: () async {
        final now = DateTime.now();
        final d = await showDatePicker(
          context: context,
          initialDate: value ?? now,
          firstDate: DateTime(now.year - 3),
          lastDate: DateTime(now.year + 3),
        );
        if (d != null) onChanged(d);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: value == null ? const Icon(Icons.event) : IconButton(icon: const Icon(Icons.clear), onPressed: () => onChanged(null)),
        ),
        child: Text(value == null ? '-' : fmtDay(value!), textDirection: TextDirection.ltr),
      ),
    );
  }
}

Widget _text(String label, TextEditingController c, {int lines = 1, TextInputType? type, Key? key}) => TextField(
      key: key,
      controller: c,
      minLines: 1,
      maxLines: lines,
      keyboardType: type,
      textDirection: TextDirection.rtl,
      decoration: InputDecoration(labelText: label),
    );

/// An account drop-down with a "new account" box under it. Typing a name that already
/// exists (spelled a little differently) picks the existing account, never a copy.
class _AccountPick extends StatelessWidget {
  const _AccountPick({required this.store, required this.repId, required this.value, required this.onChanged});

  final Store store;
  final String repId;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final accounts = store.accountsOf(repId);
    final ids = {for (final a in accounts) a.id};
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            key: const Key('account-pick'),
            initialValue: ids.contains(value) ? value : '',
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'الحساب'),
            items: [
              const DropdownMenuItem(value: '', child: Text('-')),
              for (final a in accounts) DropdownMenuItem(value: a.id, child: Text(a.name, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => onChanged(v ?? ''),
          ),
        ),
        IconButton(
          key: const Key('account-add'),
          tooltip: 'حساب جديد',
          icon: const Icon(Icons.add_business_outlined),
          onPressed: () async {
            final c = TextEditingController();
            final name = await showDialog<String>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('حساب جديد', textDirection: TextDirection.rtl),
                content: TextField(key: const Key('account-new-name'), controller: c, autofocus: true, textDirection: TextDirection.rtl, decoration: const InputDecoration(labelText: 'اسم المستشفى أو المركز')),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                  FilledButton(key: const Key('account-new-ok'), onPressed: () => Navigator.pop(ctx, c.text), child: const Text('إضافة')),
                ],
              ),
            );
            if (name == null || name.trim().isEmpty) return;
            final a = await store.addAccount(name, repId: repId);
            onChanged(a.id);
          },
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- visits

class _VisitsTab extends StatelessWidget {
  const _VisitsTab({required this.store, required this.rep, required this.year});

  final Store store;
  final Employee rep;
  final int year;

  @override
  Widget build(BuildContext context) {
    final visits = store.visitsOf(rep.id).where((v) => v.date.year == year).toList();
    final planned = visits.length;
    final done = visits.where((v) => v.done == true).length;
    final notDone = visits.where((v) => v.done == false).length;
    return Column(
      children: [
        _Bar(
          addKey: const Key('visit-add'),
          addLabel: 'زيارة جديدة',
          onAdd: () => _edit(context, null),
          onExport: (k) => _export(context, visitsTable(store, rep.id, year: year), rep, '$year', k),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: T.s4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('المخطط $planned · تمت $done · لم تتم $notDone', style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
        Expanded(
          child: visits.isEmpty
              ? const Center(child: Text('مفيش زيارات في السنة دي.', textDirection: TextDirection.rtl))
              : ListView.builder(
                  itemCount: visits.length,
                  itemBuilder: (context, i) {
                    final v = visits[i];
                    final status = v.done == null ? 'لم تُسجَّل النتيجة' : (v.done! ? 'تمت' : 'لم تتم');
                    return ListTile(
                      key: Key('visit-${v.id}'),
                      title: Text(store.sheets.accountName(v.accountId), textDirection: TextDirection.rtl),
                      subtitle: Text('${fmtDay(v.date)} · ${v.objective.isEmpty ? '-' : v.objective} · $status', textDirection: TextDirection.rtl),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (await confirm(context, title: 'حذف الزيارة', body: 'الزيارة هتتخفي من القائمة وتفضل في السجل.', ok: 'حذف', danger: true)) {
                            await store.deleteVisit(v);
                          }
                        },
                      ),
                      onTap: () => _edit(context, v),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, Visit? existing) async {
    final lk = store.sheets.lookups;
    final v = existing ??
        Visit(id: newId(), repId: rep.id, date: DateTime.now(), updatedAt: DateTime.now());
    final customer = TextEditingController(text: v.customer);
    final reason = TextEditingController(text: v.notDoneReason);
    final agreed = TextEditingController(text: v.agreed);
    final nextNote = TextEditingController(text: v.nextVisitNote);
    var accountId = v.accountId;
    var date = v.date;
    var speciality = v.speciality;
    var time = v.timePlanned;
    var planProduct = v.productPlanned;
    var objective = v.objective;
    var done = v.done;
    var discussed = v.productDiscussed;
    DateTime? next = v.nextVisitDate;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'زيارة جديدة' : 'تعديل الزيارة', textDirection: TextDirection.rtl),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _DateField(itemKey: const Key('visit-date'), label: 'التاريخ', value: date, onChanged: (d) => setS(() => date = d ?? date)),
                  const SizedBox(height: T.s3),
                  _AccountPick(store: store, repId: rep.id, value: accountId, onChanged: (id) => setS(() => accountId = id)),
                  const SizedBox(height: T.s3),
                  _text('اسم العميل', customer, key: const Key('visit-customer')),
                  const SizedBox(height: T.s3),
                  _Pick(label: 'التخصص', value: speciality, items: lk.specialities, onChanged: (x) => setS(() => speciality = x)),
                  const SizedBox(height: T.s3),
                  _Pick(label: 'AM / PM', value: time, items: const ['AM', 'PM'], onChanged: (x) => setS(() => time = x)),
                  const SizedBox(height: T.s3),
                  _Pick(label: 'المنتج المخطط', value: planProduct, items: lk.products, onChanged: (x) => setS(() => planProduct = x)),
                  const SizedBox(height: T.s3),
                  _Pick(itemKey: const Key('visit-objective'), label: 'هدف الزيارة', value: objective, items: lk.objectives, onChanged: (x) => setS(() => objective = x)),
                  const SizedBox(height: T.s3),
                  DropdownButtonFormField<String>(
                    key: const Key('visit-done'),
                    initialValue: done == null ? '' : (done! ? 'YES' : 'NO'),
                    decoration: const InputDecoration(labelText: 'تمت الزيارة؟'),
                    items: const [
                      DropdownMenuItem(value: '', child: Text('لم تُسجَّل النتيجة')),
                      DropdownMenuItem(value: 'YES', child: Text('YES')),
                      DropdownMenuItem(value: 'NO', child: Text('NO')),
                    ],
                    onChanged: (x) => setS(() => done = x == null || x.isEmpty ? null : x == 'YES'),
                  ),
                  if (done == false) ...[
                    const SizedBox(height: T.s3),
                    _text('سبب عدم الإتمام', reason, key: const Key('visit-reason')),
                  ],
                  const SizedBox(height: T.s3),
                  _Pick(label: 'المنتج اللي اتناقش', value: discussed, items: lk.products, onChanged: (x) => setS(() => discussed = x)),
                  const SizedBox(height: T.s3),
                  _text('ما تم الاتفاق عليه', agreed, lines: 3),
                  const SizedBox(height: T.s3),
                  _DateField(label: 'الزيارة القادمة', value: next, onChanged: (d) => setS(() => next = d)),
                  const SizedBox(height: T.s3),
                  _text('ملاحظة الزيارة القادمة', nextNote, lines: 2),
                  if (error != null) ...[
                    const SizedBox(height: T.s3),
                    Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error), textDirection: TextDirection.rtl),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              key: const Key('visit-save'),
              onPressed: () async {
                v
                  ..date = date
                  ..accountId = accountId
                  ..customer = customer.text.trim()
                  ..speciality = speciality
                  ..timePlanned = time
                  ..productPlanned = planProduct
                  ..objective = objective
                  ..done = done
                  ..notDoneReason = done == false ? reason.text.trim() : ''
                  ..productDiscussed = discussed
                  ..agreed = agreed.text.trim()
                  ..nextVisitDate = next
                  ..nextVisitNote = nextNote.text.trim();
                final err = await store.saveVisit(v, isNew: existing == null);
                if (err == null) {
                  if (ctx.mounted) Navigator.pop(ctx);
                } else {
                  setS(() => error = err);
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }
}

// -------------------------------------------------------------- coverage

class _CoverageTab extends StatelessWidget {
  const _CoverageTab({required this.store, required this.rep, required this.year});

  final Store store;
  final Employee rep;
  final int year;

  @override
  Widget build(BuildContext context) {
    final rows = store.coverageOf(rep.id, year);
    return Column(
      children: [
        _Bar(
          addKey: const Key('coverage-add'),
          addLabel: 'حساب في الخطة',
          onAdd: () => _add(context),
          onExport: (k) => _export(context, coverageTable(store, rep.id, year), rep, '$year', k),
        ),
        Expanded(
          child: rows.isEmpty
              ? const Center(child: Text('مفيش حسابات في خطة التغطية.', textDirection: TextDirection.rtl))
              : ListView.builder(
                  itemCount: rows.length,
                  itemBuilder: (context, i) {
                    final c = rows[i];
                    final planned = c.total;
                    final doneCount = store
                        .visitsOf(rep.id)
                        .where((v) => v.accountId == c.accountId && v.date.year == year && v.done == true)
                        .length;
                    return ListTile(
                      key: Key('coverage-${c.id}'),
                      title: Text(store.sheets.accountName(c.accountId), textDirection: TextDirection.rtl),
                      subtitle: Text('المخطط $planned · المنفذ $doneCount', textDirection: TextDirection.rtl),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (await confirm(context, title: 'حذف من الخطة', body: 'الحساب هيتشال من خطة التغطية بس.', ok: 'حذف', danger: true)) {
                            await store.deleteCoverage(c);
                          }
                        },
                      ),
                      onTap: () => _edit(context, c),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _add(BuildContext context) async {
    var accountId = '';
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('حساب في الخطة', textDirection: TextDirection.rtl),
          content: SizedBox(width: 400, child: _AccountPick(store: store, repId: rep.id, value: accountId, onChanged: (id) => setS(() => accountId = id))),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              key: const Key('coverage-next'),
              onPressed: accountId.isEmpty
                  ? null
                  : () async {
                      final c = await store.ensureCoverage(rep.id, year, accountId);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted) await _edit(context, c);
                    },
              child: const Text('التالي'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(BuildContext context, CoverageRow c) async {
    final ctls = [for (final m in c.months) TextEditingController(text: m == 0 ? '' : '$m')];
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          var total = 0;
          for (final t in ctls) {
            total += parseIntValue(t.text) ?? 0;
          }
          return AlertDialog(
            title: Text(store.sheets.accountName(c.accountId), textDirection: TextDirection.rtl),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Wrap(
                      spacing: T.s3,
                      runSpacing: T.s3,
                      children: [
                        for (var i = 0; i < 12; i++)
                          NumberField(
                            key: Key('cov-m${i + 1}'),
                            controller: ctls[i],
                            label: kMonthNames[i],
                            width: 90,
                            onChanged: (_) => setS(() {}),
                          ),
                      ],
                    ),
                    const SizedBox(height: T.s3),
                    Text('الإجمالي: $total', style: Theme.of(ctx).textTheme.titleSmall),
                    if (error != null) Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error), textDirection: TextDirection.rtl),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
              FilledButton(
                key: const Key('coverage-save'),
                onPressed: () async {
                  for (var i = 0; i < 12; i++) {
                    c.months[i] = parseIntValue(ctls[i].text) ?? 0;
                  }
                  final err = await store.saveCoverage(c);
                  if (err == null) {
                    if (ctx.mounted) Navigator.pop(ctx);
                  } else {
                    setS(() => error = err);
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------- funnel

class _FunnelTab extends StatelessWidget {
  const _FunnelTab({required this.store, required this.rep, required this.year});

  final Store store;
  final Employee rep;
  final int year;

  @override
  Widget build(BuildContext context) {
    final opps = store.opportunitiesOf(rep.id);
    final expected = opps.fold<num>(0, (a, o) => a + o.expectedAmount);
    final actual = opps.fold<num>(0, (a, o) => a + o.actualAmount);
    return Column(
      children: [
        _Bar(
          addKey: const Key('opp-add'),
          addLabel: 'فرصة جديدة',
          onAdd: () => _edit(context, null),
          onExport: (k) => _export(context, funnelTable(store, rep.id), rep, '$year', k),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: T.s4),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text('المتوقع ${expected.round()} ج.م · الفعلي ${actual.round()} ج.م', style: Theme.of(context).textTheme.bodySmall),
          ),
        ),
        Expanded(
          child: opps.isEmpty
              ? const Center(child: Text('مفيش فرص مسجلة.', textDirection: TextDirection.rtl))
              : ListView.builder(
                  itemCount: opps.length,
                  itemBuilder: (context, i) {
                    final o = opps[i];
                    return ListTile(
                      key: Key('opp-${o.id}'),
                      title: Text(store.sheets.accountName(o.accountId), textDirection: TextDirection.rtl),
                      subtitle: Text('${o.items.isEmpty ? '-' : o.items} · المتوقع ${o.expectedAmount.round()} · ${o.offer ? 'تم تقديم عرض' : 'بدون عرض'}', textDirection: TextDirection.rtl),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (await confirm(context, title: 'حذف الفرصة', body: 'الفرصة هتتخفي من القائمة وتفضل في السجل.', ok: 'حذف', danger: true)) {
                            await store.deleteOpportunity(o);
                          }
                        },
                      ),
                      onTap: () => _edit(context, o),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, Opportunity? existing) async {
    final lk = store.sheets.lookups;
    final o = existing ?? Opportunity(id: newId(), repId: rep.id, updatedAt: DateTime.now());
    final customer = TextEditingController(text: o.customer);
    final mobile = TextEditingController(text: o.mobile);
    final items = TextEditingController(text: o.items);
    final status = TextEditingController(text: o.status);
    final expected = TextEditingController(text: o.expectedAmount == 0 ? '' : '${o.expectedAmount}');
    final actual = TextEditingController(text: o.actualAmount == 0 ? '' : '${o.actualAmount}');
    var accountId = o.accountId;
    var speciality = o.speciality;
    var offer = o.offer;
    DateTime? offerDate = o.offerDate;
    var month = o.expectedMonth;
    DateTime? actualDate = o.actualDate;
    String? error;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'فرصة جديدة' : 'تعديل الفرصة', textDirection: TextDirection.rtl),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _AccountPick(store: store, repId: rep.id, value: accountId, onChanged: (id) => setS(() => accountId = id)),
                  const SizedBox(height: T.s3),
                  _text('اسم المسؤول', customer),
                  const SizedBox(height: T.s3),
                  _Pick(label: 'تخصصه', value: speciality, items: lk.specialities, onChanged: (x) => setS(() => speciality = x)),
                  const SizedBox(height: T.s3),
                  _text('رقم الموبايل', mobile, type: TextInputType.phone),
                  const SizedBox(height: T.s3),
                  _text('الأصناف المقدمة', items, lines: 2, key: const Key('opp-items')),
                  const SizedBox(height: T.s3),
                  SwitchListTile(
                    key: const Key('opp-offer'),
                    contentPadding: EdgeInsets.zero,
                    title: const Text('تم تقديم عرض رسمي'),
                    value: offer,
                    onChanged: (x) => setS(() => offer = x),
                  ),
                  if (offer) _DateField(label: 'تاريخ العرض', value: offerDate, onChanged: (d) => setS(() => offerDate = d)),
                  const SizedBox(height: T.s3),
                  _text('الوضع الحالي', status, lines: 2),
                  const SizedBox(height: T.s3),
                  NumberField(key: const Key('opp-expected'), controller: expected, label: 'المبلغ المتوقع (ج.م)', width: 440),
                  const SizedBox(height: T.s3),
                  DropdownButtonFormField<int>(
                    initialValue: month,
                    decoration: const InputDecoration(labelText: 'شهر الإقفال المتوقع'),
                    items: [
                      const DropdownMenuItem(value: 0, child: Text('-')),
                      for (var i = 0; i < 12; i++) DropdownMenuItem(value: i + 1, child: Text(kMonthNames[i])),
                    ],
                    onChanged: (x) => setS(() => month = x ?? 0),
                  ),
                  const SizedBox(height: T.s3),
                  NumberField(controller: actual, label: 'المبلغ الفعلي (ج.م)', width: 440),
                  const SizedBox(height: T.s3),
                  _DateField(label: 'تاريخ الفعلي', value: actualDate, onChanged: (d) => setS(() => actualDate = d)),
                  if (error != null) ...[
                    const SizedBox(height: T.s3),
                    Text(error!, style: TextStyle(color: Theme.of(ctx).colorScheme.error), textDirection: TextDirection.rtl),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            FilledButton(
              key: const Key('opp-save'),
              onPressed: () async {
                o
                  ..accountId = accountId
                  ..customer = customer.text.trim()
                  ..speciality = speciality
                  ..mobile = mobile.text.trim()
                  ..items = items.text.trim()
                  ..offer = offer
                  ..offerDate = offer ? offerDate : null
                  ..status = status.text.trim()
                  ..expectedAmount = parseNumber(expected.text) ?? 0
                  ..expectedMonth = month
                  ..actualAmount = parseNumber(actual.text) ?? 0
                  ..actualDate = actualDate;
                final err = await store.saveOpportunity(o, isNew: existing == null);
                if (err == null) {
                  if (ctx.mounted) Navigator.pop(ctx);
                } else {
                  setS(() => error = err);
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- lists

class _ListsTab extends StatelessWidget {
  const _ListsTab({required this.store});

  final Store store;

  @override
  Widget build(BuildContext context) {
    final lk = store.sheets.lookups;
    return ListView(
      padding: const EdgeInsets.all(T.s3),
      children: [
        _ListCard(store: store, title: 'المنتجات', list: lk.products, keyName: 'products'),
        _ListCard(store: store, title: 'التخصصات', list: lk.specialities, keyName: 'specialities'),
        _ListCard(store: store, title: 'أهداف الزيارة', list: lk.objectives, keyName: 'objectives'),
        _ListCard(store: store, title: 'أنواع الحسابات', list: lk.accountTypes, keyName: 'types'),
        _ListCard(store: store, title: 'المناطق', list: lk.areas, keyName: 'areas'),
      ],
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({required this.store, required this.title, required this.list, required this.keyName});

  final Store store;
  final String title;
  final List<String> list;
  final String keyName;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ExpansionTile(
        key: Key('list-$keyName'),
        title: Text('$title (${list.length})', textDirection: TextDirection.rtl),
        children: [
          for (final v in list)
            ListTile(
              dense: true,
              title: Text(v, textDirection: TextDirection.rtl),
              trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => store.removeLookup(list, v)),
            ),
          ListTile(
            key: Key('list-$keyName-add'),
            leading: const Icon(Icons.add),
            title: const Text('إضافة'),
            onTap: () async {
              final c = TextEditingController();
              final value = await showDialog<String>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: Text(title, textDirection: TextDirection.rtl),
                  content: TextField(key: Key('list-$keyName-field'), controller: c, autofocus: true, textDirection: TextDirection.rtl),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
                    FilledButton(key: Key('list-$keyName-ok'), onPressed: () => Navigator.pop(ctx, c.text), child: const Text('إضافة')),
                  ],
                ),
              );
              if (value != null) await store.addLookup(list, value);
            },
          ),
        ],
      ),
    );
  }
}
