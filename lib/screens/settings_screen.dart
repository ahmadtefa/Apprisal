import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/store.dart';
import '../design.dart';
import '../export/files.dart';
import '../i18n.dart';
import '../models/template.dart';
import '../ui.dart';
import 'pin_dialogs.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.store});

  final Store store;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _manager;
  late TextEditingController _pin;
  late bool _allowReopen;
  final Map<String, TextEditingController> _weights = {};
  final Map<String, TextEditingController> _labels = {};
  final Map<String, TextEditingController> _ratingMin = {};

  @override
  void initState() {
    super.initState();
    final s = widget.store.settings;
    _manager = TextEditingController(text: s.managerName);
    _pin = TextEditingController();
    _allowReopen = s.allowReopen;
    for (final line in s.template.allLines) {
      _weights[line.key] = TextEditingController(text: '${line.max}');
      _labels[line.key] = TextEditingController(text: line.label);
    }
    for (var i = 0; i < s.ratings.length; i++) {
      _ratingMin['$i'] = TextEditingController(text: '${s.ratings[i].minPercent}');
    }
  }

  @override
  void dispose() {
    _manager.dispose();
    _pin.dispose();
    for (final c in _weights.values) {
      c.dispose();
    }
    for (final c in _labels.values) {
      c.dispose();
    }
    for (final c in _ratingMin.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _backup() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final d = DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final name = 'apprisal_backup_${d.year}-${two(d.month)}-${two(d.day)}.json';
      final saved = await saveBytes(name, Uint8List.fromList(utf8.encode(widget.store.exportJson())), allowedExtensions: ['json']);
      if (saved != null) messenger.showSnackBar(const SnackBar(content: Text('تم حفظ النسخة الاحتياطية.')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('تعذر حفظ النسخة الاحتياطية.')));
    }
  }

  Future<void> _restore() async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await pickBytes(allowedExtensions: ['json']);
      if (bytes == null) return;
      final report = await widget.store.importJson(utf8.decode(bytes));
      if (!mounted) return;
      setState(() {});
      messenger.showSnackBar(SnackBar(content: Text(report.summary)));
    } on FormatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message.isEmpty ? 'الملف غير صالح.' : e.message)));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('الملف غير صالح ولم يُستورد منه شيء.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = widget.store.settings;
    return ListView(
      padding: const EdgeInsets.only(top: T.s3, bottom: T.s6),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(T.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('نسخة احتياطية', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: T.s3),
                Wrap(spacing: T.s3, runSpacing: T.s3, children: [
                  FilledButton.icon(key: const Key('backup'), onPressed: _backup, icon: const Icon(Icons.save_alt), label: const Text('حفظ نسخة احتياطية')),
                  OutlinedButton.icon(key: const Key('restore'), onPressed: _restore, icon: const Icon(Icons.restore), label: const Text('استرجاع من ملف')),
                ]),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(T.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('الاسم والتوقيع', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: T.s3),
                TextField(
                  controller: _manager,
                  textDirection: TextDirection.rtl,
                  decoration: const InputDecoration(labelText: 'اسم المدير المباشر'),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: ListTile(
            key: const Key('manager-pin'),
            leading: const Icon(Icons.lock_outline),
            title: Text(context.t('pin.managerTitle')),
            subtitle: Text('${context.t(widget.store.settings.managerPin.isSet ? 'pin.status.set' : 'pin.status.none')}\n${context.t('pin.managerHint')}'),
            isThreeLine: true,
            trailing: FilledButton.tonal(
              onPressed: () async {
                await askNewPin(context, widget.store, title: context.t('pin.managerTitle'));
                if (mounted) setState(() {});
              },
              child: Text(context.t(widget.store.settings.managerPin.isSet ? 'pin.change' : 'pin.set')),
            ),
          ),
        ),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                value: _allowReopen,
                onChanged: (v) => setState(() => _allowReopen = v),
                title: const Text('السماح بإعادة فتح التقييمات'),
                subtitle: const Text('مقفول افتراضياً. لو اتفتح، أي إعادة فتح بتطلب الرقم السري وبتتسجل باسم اللي فتحها.'),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(T.s4, 0, T.s4, T.s4),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _pin,
                        obscureText: true,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: 'الرقم السري لإعادة الفتح',
                          helperText: s.reopenPinHash.isEmpty ? 'مفيش رقم مسجل' : 'الرقم السري متسجل. اكتب رقم جديد لو عايز تغيّره.',
                        ),
                      ),
                    ),
                    const SizedBox(width: T.s2),
                    FilledButton.tonal(
                      onPressed: () async {
                        if (_pin.text.trim().length < 4) {
                          toast(context, 'الرقم السري لازم ٤ أرقام على الأقل.', error: true);
                          return;
                        }
                        final next = widget.store.settings.copy()..reopenPinHash = pinHash(_pin.text);
                        await widget.store.saveSettings(next);
                        _pin.clear();
                        if (!mounted) return;
                        setState(() {});
                        toast(context, 'اتحفظ الرقم السري.');
                      },
                      child: const Text('حفظ الرقم'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(T.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('أوزان التقييم', style: Theme.of(context).textTheme.titleSmall),
                    const Spacer(),
                    Text('المجموع الكامل: ${s.template.total}', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.primary)),
                  ],
                ),
                const SizedBox(height: T.s1),
                Text(
                  'كل بند ووزنه. التغيير بيسري على التقييمات الجديدة، ومش بيرجع يعدّل تقييم اتوقّع.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: T.s2),
                for (final section in s.template.sections) _sectionEditor(context, section),
                const SizedBox(height: T.s2),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.icon(
                    onPressed: _saveWeights,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('حفظ الأوزان'),
                  ),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(T.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('تقديرات النسبة', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: T.s1),
                Text(
                  'من أي نسبة يبدأ كل تقدير. النسبة من مجموع البنود في التقييم.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: T.s2),
                for (var i = 0; i < s.ratings.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: T.s2),
                    child: Row(
                      children: [
                        RatingBadge(label: s.ratings[i].label),
                        const SizedBox(width: T.s3),
                        SizedBox(width: 90, child: NumberField(controller: _ratingMin['$i']!)),
                        const SizedBox(width: T.s2),
                        Text('%', style: Theme.of(context).textTheme.labelMedium),
                      ],
                    ),
                  ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.tonal(
                    onPressed: () async {
                      await widget.store.saveSettings(s);
                      if (!mounted) return;
                      toast(context, 'اتحفظت الإعدادات.');
                    },
                    child: const Text('حفظ التقديرات'),
                  ),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(T.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('آخر الأحداث', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: T.s2),
                if (widget.store.data.audit.isEmpty)
                  Text('مفيش أحداث مسجلة لسه.', style: Theme.of(context).textTheme.bodySmall)
                else
                  for (final a in widget.store.data.audit.reversed.take(12))
                    Padding(
                      padding: const EdgeInsets.only(bottom: T.s1),
                      child: Text(
                        '${fmtDate(a.at)} · ${a.action} · ${a.detail}${a.by.isEmpty ? '' : ' · ${a.by}'}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _sectionEditor(BuildContext context, ScoreSection section) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: T.s2),
        title: Row(
          children: [
            Expanded(child: Text(section.label, style: Theme.of(context).textTheme.bodyMedium)),
            Text('${section.max}', style: Theme.of(context).textTheme.labelMedium),
          ],
        ),
        children: [
          for (final group in section.groups) ...[
            Padding(
              padding: const EdgeInsets.only(top: T.s2, bottom: T.s1),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(group.label, style: Theme.of(context).textTheme.labelMedium),
              ),
            ),
            for (final line in group.lines)
              Padding(
                padding: const EdgeInsets.only(bottom: T.s1),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _labels[line.key],
                        textDirection: TextDirection.rtl,
                        decoration: const InputDecoration(isDense: true, border: InputBorder.none),
                      ),
                    ),
                    const SizedBox(width: T.s2),
                    SizedBox(width: 70, child: NumberField(controller: _weights[line.key]!)),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _saveWeights() async {
    final base = widget.store.settings.template;
    final sections = <ScoreSection>[];
    for (final section in base.sections) {
      final groups = <ScoreGroup>[];
      for (final group in section.groups) {
        final lines = <ScoreLine>[];
        for (final line in group.lines) {
          final w = parseIntValue(_weights[line.key]?.text ?? '') ?? line.max;
          final label = (_labels[line.key]?.text ?? line.label).trim();
          lines.add(line.copyWith(max: w < 0 ? 0 : w, label: label.isEmpty ? line.label : label));
        }
        groups.add(group.copyWith(lines: lines));
      }
      sections.add(section.copyWith(groups: groups));
    }
    final next = widget.store.settings.copy()
      ..template = ScoreTemplate(sections: sections)
      ..managerName = _manager.text.trim()
      ..allowReopen = _allowReopen;
    await widget.store.saveSettings(next);
    if (!mounted) return;
    setState(() {});
    toast(context, 'اتحفظت الأوزان.');
  }
}
