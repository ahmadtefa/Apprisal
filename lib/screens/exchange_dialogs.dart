import 'package:flutter/material.dart';

import '../data/sheets_ops.dart';
import '../data/store.dart';
import '../design.dart';
import '../exchange/exchange.dart';
import '../exchange/legacy_import.dart';
import '../export/files.dart';
import '../models/employee.dart';

/// The rep writes one file for the manager.
Future<void> sendExchangeFile(BuildContext context, Store store, Employee rep, {bool backup = false}) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final d = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final bytes = buildExchangeFile(store, rep, backup: backup, now: d);
    await store.commit(backup ? 'نسخة احتياطية xlsx' : 'ملف للمدير', rep.name);
    final seq = store.sheets.exportSeq[rep.id] ?? 1;
    final name = 'REP-${safeName(rep.name)}_${d.year}-${two(d.month)}-${two(d.day)}_v$seq.xlsx';
    final saved = await saveBytes(name, bytes, allowedExtensions: ['xlsx']);
    if (saved != null) messenger.showSnackBar(const SnackBar(content: Text('تم حفظ الملف. ابعته للمدير على واتساب أو إيميل.')));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('تعذر إنشاء الملف.')));
  }
}

/// The manager picks a rep's file; the dialog shows what it would do before anything changes.
Future<void> uploadExchangeFile(BuildContext context, Store store) async {
  final bytes = await pickBytes(allowedExtensions: ['xlsx']);
  if (bytes == null || !context.mounted) return;
  final preview = previewExchange(store, bytes, fileName: 'file.xlsx');
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => _PreviewDialog(store: store, preview: preview),
  );
}

class _PreviewDialog extends StatefulWidget {
  const _PreviewDialog({required this.store, required this.preview});

  final Store store;
  final ExchangePreview preview;

  @override
  State<_PreviewDialog> createState() => _PreviewDialogState();
}

class _PreviewDialogState extends State<_PreviewDialog> {
  String? _message;

  @override
  Widget build(BuildContext context) {
    final p = widget.preview;
    final scheme = Theme.of(context).colorScheme;
    if (!p.ok) {
      return AlertDialog(
        title: const Text('الملف مرفوض', textDirection: TextDirection.rtl),
        content: Text(p.fileError ?? '', key: const Key('upload-file-error'), textDirection: TextDirection.rtl),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('تمام'))],
      );
    }
    final lines = <String>[
      'المندوب: ${p.repName}${p.createRep ? ' (هيتضاف كمندوب جديد)' : ''}',
      'جديد ${p.added} · محدَّث ${p.updated} · متجاهَل ${p.skipped} · مرفوض ${p.rejected}',
      if (p.accountMerge.isNotEmpty) 'حسابات هتتدمج مع حسابات موجودة بنفس الاسم: ${p.accountMerge.length}',
      if (p.unknownLookups.isNotEmpty) 'قيم جديدة مش في القوائم (مش هتتضاف تلقائي): ${p.unknownLookups.length}',
      if (p.duplicate) 'الملف ده اتسجّل قبل كده، فمش هيتكرر.',
      if (p.older && !p.duplicate) 'تنبيه: رقم الملف (${p.seq}) مش أحدث من آخر ملف اتسجّل لنفس المندوب.',
    ];
    return AlertDialog(
      title: const Text('معاينة ملف المندوب', textDirection: TextDirection.rtl),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final l in lines) Padding(padding: const EdgeInsets.only(bottom: T.s2), child: Text(l, textDirection: TextDirection.rtl)),
              if (p.errors.isNotEmpty) ...[
                const SizedBox(height: T.s2),
                Text('صفوف مرفوضة', style: Theme.of(context).textTheme.titleSmall),
                for (final e in p.errors.take(8))
                  Text('${e.sheet} · صف ${e.row} · ${e.column}: ${e.reason}', style: TextStyle(color: scheme.error, fontSize: 12), textDirection: TextDirection.rtl),
                if (p.errors.length > 8) Text('وغيرها ${p.errors.length - 8}', textDirection: TextDirection.rtl),
              ],
              if (_message != null) Padding(padding: const EdgeInsets.only(top: T.s3), child: Text(_message!, textDirection: TextDirection.rtl)),
            ],
          ),
        ),
      ),
      actions: [
        if (p.errors.isNotEmpty)
          TextButton(
            onPressed: () async {
              final saved = await saveBytes('import_errors.xlsx', importErrorsXlsx(p), allowedExtensions: ['xlsx']);
              if (saved != null) setState(() => _message = 'تم حفظ ملف الأخطاء. ابعته للمندوب يصحح.');
            },
            child: const Text('حفظ ملف الأخطاء'),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
        FilledButton(
          key: const Key('upload-apply'),
          onPressed: p.duplicate
              ? null
              : () async {
                  final nav = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);
                  final err = await applyExchange(widget.store, p);
                  if (!mounted) return;
                  if (err != null) {
                    setState(() => _message = err);
                  } else {
                    nav.pop();
                    messenger.showSnackBar(const SnackBar(content: Text('تم استيراد الملف.')));
                  }
                },
          child: const Text('استيراد'),
        ),
      ],
    );
  }
}

/// The manager picks one of the rep's own Excel sheets (Funnel, Report & plan, Coverage list).
Future<void> uploadLegacyFile(BuildContext context, Store store, Employee rep) async {
  final bytes = await pickBytes(allowedExtensions: ['xlsx']);
  if (bytes == null || !context.mounted) return;
  final preview = previewLegacyWorkbook(store, bytes, rep, fileName: 'sheets.xlsx');
  await showDialog<void>(
    context: context,
    builder: (ctx) => _PreviewDialog(store: store, preview: preview),
  );
}
