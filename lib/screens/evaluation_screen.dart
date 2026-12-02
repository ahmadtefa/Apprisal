import 'dart:async';

import 'package:flutter/material.dart';

import '../data/store.dart';
import '../design.dart';
import '../export/files.dart';
import '../export/xlsx_export.dart';
import '../pdf/evaluation_pdf.dart';
import '../models/evaluation.dart';
import '../models/settings.dart';
import '../models/template.dart';
import '../ui.dart';
import 'summary_card.dart';

/// One rep's evaluation: every line is one tap (or one measured figure), and the
/// percentages update as the manager works.
class EvaluationScreen extends StatefulWidget {
  const EvaluationScreen({super.key, required this.store, required this.evaluation});

  final Store store;
  final Evaluation evaluation;

  @override
  State<EvaluationScreen> createState() => _EvaluationScreenState();
}

class _EvaluationScreenState extends State<EvaluationScreen> {
  late Evaluation _e = widget.evaluation;
  final Map<String, TextEditingController> _inputCtl = {};
  final Map<String, TextEditingController> _targetCtl = {};
  Timer? _saveTimer;

  bool get _locked => _e.isSigned;

  @override
  void initState() {
    super.initState();
    for (final line in _e.template.allLines) {
      final entry = _e.lines[line.key];
      _inputCtl[line.key] = TextEditingController(text: _numText(entry?.input));
      _targetCtl[line.key] = TextEditingController(text: _numText(entry?.target));
    }
  }

  String _numText(num? v) {
    if (v == null) return '';
    if (v == v.roundToDouble()) return v.round().toString();
    return v.toString();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    for (final c in _inputCtl.values) {
      c.dispose();
    }
    for (final c in _targetCtl.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _changed() {
    setState(() {});
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 400), () {
      if (!_locked) widget.store.saveDraft(_e);
    });
  }

  Future<void> _export(String kind) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final base = 'تقييم_${safeName(_e.employeeName)}_${_e.year}_Q${_e.quarter}';
      final saved = kind == 'pdf'
          ? await saveBytes('$base.pdf', await buildEvaluationPdf(_e, widget.store.settings), allowedExtensions: ['pdf'])
          : await saveBytes('$base.xlsx', buildEvaluationXlsx(_e, widget.store.settings), allowedExtensions: ['xlsx']);
      if (saved != null) messenger.showSnackBar(const SnackBar(content: Text('تم حفظ الملف.')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('تعذر تصدير الملف. جرّب مرة ثانية.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.store.settings;
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_e.employeeName, textDirection: TextDirection.rtl),
            Text(_e.quarterLabel, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            key: const Key('export-menu'),
            icon: const Icon(Icons.ios_share),
            tooltip: 'تصدير',
            onSelected: _export,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'pdf', child: Text('تصدير PDF')),
              PopupMenuItem(value: 'xlsx', child: Text('تصدير Excel')),
            ],
          ),
          if (!_locked && widget.store.isManager)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FilledButton.icon(
                onPressed: _signOff,
                icon: const Icon(Icons.verified_outlined),
                label: const Text('توقيع'),
              ),
            ),
          if (_locked && widget.store.isManager)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FilledButton.tonalIcon(
                onPressed: _reopen,
                icon: const Icon(Icons.lock_open),
                label: const Text('إعادة فتح'),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _headerCard(context, settings),
          for (final section in _e.template.sections) _sectionCard(context, section),
          _summaryCard(context, settings),
          _notesCard(context),
          if (_locked) _signaturesCard(context),
        ],
      ),
      bottomNavigationBar: _bottomBar(context, settings),
    );
  }

  Widget _headerCard(BuildContext context, AppSettings settings) {
    final scheme = Theme.of(context).colorScheme;
    final region = _e.region.isEmpty ? 'بدون منطقة' : _e.region;
    final department = _e.department.isEmpty ? 'بدون قسم' : _e.department;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$region · $department',
                    textDirection: TextDirection.rtl,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                Chip(
                  label: Text(_locked ? 'موقَّع ومقفول' : 'مسودة'),
                  backgroundColor: _locked ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                ),
              ],
            ),
            if (_locked && _e.managerSignedAt != null) ...[
              const SizedBox(height: 6),
              Text('وقّع: ${_e.managerName} · ${fmtDate(_e.managerSignedAt)}', textDirection: TextDirection.rtl),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionCard(BuildContext context, ScoreSection section) {
    final scheme = Theme.of(context).colorScheme;
    final score = _e.sectionManager(section);
    final pct = _e.sectionPercent(section);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: true,
        title: Row(
          children: [
            Expanded(child: Text(section.label, textDirection: TextDirection.rtl, style: Theme.of(context).textTheme.titleMedium)),
            Text('$score / ${section.max}', style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
        subtitle: Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: section.max == 0 ? 0 : (score / section.max).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(fmtPercent(pct), style: Theme.of(context).textTheme.labelLarge),
          ],
        ),
        children: [
          for (final group in section.groups) _groupBlock(context, group, section),
        ],
      ),
    );
  }

  Widget _groupBlock(BuildContext context, ScoreGroup group, ScoreSection section) {
    final scheme = Theme.of(context).colorScheme;
    final single = section.key == 'sales';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!single)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(child: Text(group.label, textDirection: TextDirection.rtl, style: Theme.of(context).textTheme.titleSmall)),
                  Text('${_e.groupManager(group)} / ${group.max}', style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(width: 8),
                  Text(fmtPercent(_e.groupPercent(group)), style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.primary)),
                ],
              ),
            ),
          for (final line in group.lines) _lineBlock(context, line),
        ],
      ),
    );
  }

  Widget _lineBlock(BuildContext context, ScoreLine line) {
    switch (line.kind) {
      case LineKind.score:
        return ScoreLineTile(line: line, entry: _e.entry(line.key), locked: _locked, onChanged: _changed);
      case LineKind.percent:
        return PercentLineTile(
          line: line,
          entry: _e.entry(line.key),
          locked: _locked,
          inputCtl: _inputCtl[line.key]!,
          targetCtl: _targetCtl[line.key]!,
          onChanged: _changed,
        );
      case LineKind.bands:
        return BandsLineTile(
          line: line,
          entry: _e.entry(line.key),
          locked: _locked,
          inputCtl: _inputCtl[line.key]!,
          onChanged: _changed,
        );
      case LineKind.toggle:
        return ToggleLineTile(line: line, entry: _e.entry(line.key), locked: _locked, onChanged: _changed);
    }
  }

  Widget _summaryCard(BuildContext context, AppSettings settings) =>
      EvaluationSummary(evaluation: _e, settings: settings);

  Widget _notesCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: TextFormField(
          initialValue: _e.notes,
          readOnly: _locked,
          textDirection: TextDirection.rtl,
          minLines: 2,
          maxLines: 5,
          decoration: const InputDecoration(labelText: 'ملاحظات المدير (اختياري)', border: InputBorder.none),
          onChanged: (v) {
            _e.notes = v;
            _changed();
          },
        ),
      ),
    );
  }

  Widget _signaturesCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('التوقيعات', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            Text('المدير المباشر: ${_e.managerName} · ${fmtDate(_e.managerSignedAt)}', textDirection: TextDirection.rtl),
            Text(
              _e.employeeSignature.isEmpty
                  ? 'توقيع المندوب: لم يوقّع بعد'
                  : 'المندوب: ${_e.employeeSignature} · ${fmtDate(_e.employeeSignedAt)}',
              textDirection: TextDirection.rtl,
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar(BuildContext context, AppSettings settings) {
    final scheme = Theme.of(context).colorScheme;
    final total = _e.managerTotal;
    final pct = _e.percent;
    final rating = _e.rating(settings.ratings);
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Text('$total / ${_e.maxTotal}', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(width: 10),
                Text(fmtPercent(pct), style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.primary)),
                const Spacer(),
                RatingBadge(label: rating.isEmpty ? '—' : rating, dense: true),
              ],
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 30,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final s in _e.template.sections)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: Chip(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        labelStyle: Theme.of(context).textTheme.labelSmall,
                        label: Text('${s.label} ${fmtPercent(_e.sectionPercent(s))}'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _signOff() async {
    final manager = TextEditingController(text: _e.managerName.isEmpty ? widget.store.settings.managerName : _e.managerName);
    final employee = TextEditingController(text: _e.employeeSignature);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('توقيع التقييم وإقفاله'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('بعد التوقيع التقييم بيتقفل ومايتعدلش غير بإعادة فتح من الإعدادات.', textDirection: TextDirection.rtl),
            const SizedBox(height: 10),
            TextField(
              controller: manager,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'اسم المدير المباشر'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: employee,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'اسم المندوب (اختياري)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('توقيع')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await widget.store.signOff(_e, managerName: manager.text, employeeSignature: employee.text);
    if (!mounted) return;
    if (err != null) {
      toast(context, err, error: true);
      return;
    }
    setState(() {});
    toast(context, 'اتوقّع التقييم واتقفل.');
  }

  Future<void> _reopen() async {
    final pin = TextEditingController();
    final by = TextEditingController(text: widget.store.settings.managerName);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعادة فتح التقييم'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('إعادة الفتح مسجّلة باسم اللي بيفتحها. اكتب الرقم السري.', textDirection: TextDirection.rtl),
            const SizedBox(height: 10),
            TextField(
              controller: by,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(labelText: 'اسم من يعيد الفتح'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: pin,
              obscureText: true,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(labelText: 'الرقم السري'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('فتح')),
        ],
      ),
    );
    if (ok != true) return;
    final err = await widget.store.reopen(_e, pin: pin.text, by: by.text);
    if (!mounted) return;
    if (err != null) {
      toast(context, err, error: true);
      return;
    }
    setState(() {});
    toast(context, 'اتفتح التقييم للتعديل.');
  }
}

/// A scored line: the possible values are a single row and one tap sets the
/// value. Five-point lines and shorter are chips; ten-point lines are a slider
/// with the value shown large, because eleven chips do not fit a phone.
class ScoreLineTile extends StatelessWidget {
  const ScoreLineTile({super.key, required this.line, required this.entry, required this.locked, required this.onChanged});

  final ScoreLine line;
  final LineEntry entry;
  final bool locked;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final manager = entry.manager;
    final self = entry.self;
    Widget labelled(String label, Widget child) => Row(
          children: [
            SizedBox(
              width: 56,
              child: Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
            ),
            Expanded(child: child),
          ],
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: T.s2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(line.label, textDirection: TextDirection.rtl, style: Theme.of(context).textTheme.titleSmall)),
              Text(
                '${manager ?? 0} / ${line.max}',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.primary),
              ),
            ],
          ),
          const SizedBox(height: T.s1),
          labelled(
            'المدير',
            line.max <= 5
                ? _chips(context, manager, line.max, (v) {
                    entry.manager = v;
                    onChanged();
                  }, primary: true)
                : _slider(context, manager, (v) {
                    entry.manager = v;
                    onChanged();
                  }, primary: true),
          ),
          const SizedBox(height: T.s1),
          labelled(
            'المندوب',
            line.max <= 5
                ? _chips(context, self, line.max, (v) {
                    entry.self = v;
                    onChanged();
                  })
                : _slider(context, self, (v) {
                    entry.self = v;
                    onChanged();
                  }),
          ),
        ],
      ),
    );
  }

  Widget _chips(BuildContext context, int? value, int max, ValueChanged<int> onPick, {bool primary = false}) {
    final scheme = Theme.of(context).colorScheme;
    final fill = primary ? scheme.primary : scheme.secondaryContainer;
    final onFill = primary ? scheme.onPrimary : scheme.onSecondaryContainer;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (var i = 0; i <= max; i++)
          SizedBox(
            height: 38,
            width: 38,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(38, 38),
                backgroundColor: value == i ? fill : null,
                foregroundColor: value == i ? onFill : scheme.onSurface,
                side: BorderSide(color: value == i ? fill : scheme.outlineVariant),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(T.rSm)),
              ),
              onPressed: locked ? null : () => onPick(i),
              child: Text('$i', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            ),
          ),
      ],
    );
  }

  Widget _slider(BuildContext context, int? value, ValueChanged<int> onPick, {bool primary = false}) {
    final scheme = Theme.of(context).colorScheme;
    final color = primary ? scheme.primary : scheme.secondary;
    final v = (value ?? 0).toDouble();
    return Row(
      children: [
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 5,
              activeTrackColor: color,
              thumbColor: color,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
            ),
            child: Slider(
              value: v,
              min: 0,
              max: line.max.toDouble(),
              divisions: line.max,
              label: '${value ?? 0}',
              onChanged: locked ? null : (nv) => onPick(nv.round()),
            ),
          ),
        ),
        SizedBox(
          width: 32,
          child: Text(
            '${value ?? 0}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: color),
          ),
        ),
      ],
    );
  }
}

/// The sales target line: actual sales and the target, and the score follows.
class PercentLineTile extends StatelessWidget {
  const PercentLineTile({
    super.key,
    required this.line,
    required this.entry,
    required this.locked,
    required this.inputCtl,
    required this.targetCtl,
    required this.onChanged,
  });

  final ScoreLine line;
  final LineEntry entry;
  final bool locked;
  final TextEditingController inputCtl;
  final TextEditingController targetCtl;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final target = entry.target;
    final pct = target != null && target > 0 ? (entry.input ?? 0) * 100 / target : (entry.input ?? 0);
    final shown = pct > 100 ? 100 : pct;
    final score = (line.max * shown / 100).round();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: T.s2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(line.label, textDirection: TextDirection.rtl, style: Theme.of(context).textTheme.titleSmall)),
              Text('$score / ${line.max}', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.primary)),
            ],
          ),
          const SizedBox(height: T.s2),
          Row(
            children: [
              NumberField(
                controller: inputCtl,
                enabled: !locked,
                label: 'المحقق',
                width: 100,
                onChanged: (v) {
                  entry.input = parseNumber(v);
                  onChanged();
                },
              ),
              const SizedBox(width: T.s2),
              NumberField(
                controller: targetCtl,
                enabled: !locked,
                label: 'المستهدف',
                width: 100,
                onChanged: (v) {
                  entry.target = parseNumber(v);
                  onChanged();
                },
              ),
              const SizedBox(width: T.s3),
              Text(fmtPercent(shown), style: Theme.of(context).textTheme.titleSmall?.copyWith(color: scheme.primary)),
            ],
          ),
          if (line.hint.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: T.s1),
              child: Text(line.hint, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant), textDirection: TextDirection.rtl),
            ),
        ],
      ),
    );
  }
}

/// A counted line: how many customers or items, and how far the next band is.
class BandsLineTile extends StatelessWidget {
  const BandsLineTile({
    super.key,
    required this.line,
    required this.entry,
    required this.locked,
    required this.inputCtl,
    required this.onChanged,
  });

  final ScoreLine line;
  final LineEntry entry;
  final bool locked;
  final TextEditingController inputCtl;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = entry.input ?? 0;
    final bands = List<ScoreBand>.from(line.bands)..sort((a, b) => b.atLeast.compareTo(a.atLeast));
    var score = 0;
    for (final b in bands) {
      if (count >= b.atLeast) {
        score = b.score;
        break;
      }
    }
    ScoreBand? next;
    for (final b in bands.reversed) {
      if (count < b.atLeast) {
        next = b;
        break;
      }
    }
    final hint = next == null ? 'الدرجة كاملة.' : '${_countText(next.atLeast - count)} كمان = ${next.score} من ${line.max}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: T.s2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(line.label, textDirection: TextDirection.rtl, style: Theme.of(context).textTheme.titleSmall)),
              Text('$score / ${line.max}', style: Theme.of(context).textTheme.labelLarge?.copyWith(color: scheme.primary)),
            ],
          ),
          const SizedBox(height: T.s2),
          Row(
            children: [
              NumberField(
                controller: inputCtl,
                enabled: !locked,
                label: 'العدد',
                onChanged: (v) {
                  entry.input = parseNumber(v);
                  onChanged();
                },
              ),
              const SizedBox(width: T.s3),
              Expanded(
                child: Text(hint, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant), textDirection: TextDirection.rtl),
              ),
            ],
          ),
          if (line.hint.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: T.s1),
              child: Text(line.hint, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant), textDirection: TextDirection.rtl),
            ),
        ],
      ),
    );
  }

  String _countText(num n) {
    final whole = n.round();
    if (whole <= 1) return 'واحد';
    if (whole == 2) return 'اتنين';
    return '$whole';
  }
}

class ToggleLineTile extends StatelessWidget {
  const ToggleLineTile({super.key, required this.line, required this.entry, required this.locked, required this.onChanged});

  final ScoreLine line;
  final LineEntry entry;
  final bool locked;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SwitchListTile(
      value: entry.flag == true,
      onChanged: locked
          ? null
          : (v) {
              entry.flag = v;
              onChanged();
            },
      title: Text(line.label, textDirection: TextDirection.rtl),
      subtitle: Text(
        '${entry.flag == true ? line.max : 0} / ${line.max}',
        textDirection: TextDirection.rtl,
        style: TextStyle(color: scheme.onSurfaceVariant),
      ),
      contentPadding: EdgeInsets.zero,
    );
  }
}
