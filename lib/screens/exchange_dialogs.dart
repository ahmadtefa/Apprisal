import 'package:flutter/material.dart';
import '../i18n.dart';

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
  final okMsg = context.t('ex_saved');
  final failMsg = context.t('ex_fail');
  try {
    final d = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    final bytes = buildExchangeFile(store, rep, backup: backup, now: d);
    await store.commit(backup ? 'نسخة احتياطية xlsx' : 'ملف للمدير', rep.name);
    final seq = store.sheets.exportSeq[rep.id] ?? 1;
    final name = 'REP-${safeName(rep.name)}_${d.year}-${two(d.month)}-${two(d.day)}_v$seq.xlsx';
    final saved = await saveBytes(name, bytes, allowedExtensions: ['xlsx']);
    if (saved != null) messenger.showSnackBar(SnackBar(content: Text(okMsg)));
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(failMsg)));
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
    final okMsg = context.t('ex_imported');
    final scheme = Theme.of(context).colorScheme;
    if (!p.ok) {
      return AlertDialog(
        title: Text(context.t('ex_rejected')),
        content: Text(p.fileError ?? '', key: const Key('upload-file-error')),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('ex_ok')))],
      );
    }
    final lines = <String>[
      fill(context.t('ex_rep'), {'name': p.repName, 'new': p.createRep ? context.t('ex_rep_new') : ''}),
      fill(context.t('ex_counts'), {'a': '${p.added}', 'u': '${p.updated}', 's': '${p.skipped}', 'r': '${p.rejected}'}),
      if (p.accountMerge.isNotEmpty) fill(context.t('ex_merge'), {'n': '${p.accountMerge.length}'}),
      if (p.unknownLookups.isNotEmpty) fill(context.t('ex_unknown'), {'n': '${p.unknownLookups.length}'}),
      if (p.duplicate) context.t('ex_dup'),
      if (p.older && !p.duplicate) fill(context.t('ex_older'), {'n': '${p.seq}'}),
    ];
    return AlertDialog(
      title: Text(context.t('ex_preview')),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final l in lines) Padding(padding: const EdgeInsets.only(bottom: T.s2), child: Text(l)),
              if (p.errors.isNotEmpty) ...[
                const SizedBox(height: T.s2),
                Text(context.t('ex_err_title'), style: Theme.of(context).textTheme.titleSmall),
                for (final e in p.errors.take(8))
                  Text(fill(context.t('ex_err_row'), {'sheet': e.sheet, 'row': '${e.row}', 'col': '${e.column}', 'reason': e.reason}), style: TextStyle(color: scheme.error, fontSize: 12)),
                if (p.errors.length > 8) Text(fill(context.t('ex_more'), {'n': '${p.errors.length - 8}'})),
              ],
              if (_message != null) Padding(padding: const EdgeInsets.only(top: T.s3), child: Text(_message!)),
            ],
          ),
        ),
      ),
      actions: [
        if (p.errors.isNotEmpty)
          TextButton(
            onPressed: () async {
              final saved = await saveBytes('import_errors.xlsx', importErrorsXlsx(p), allowedExtensions: ['xlsx']);
              if (saved != null) setState(() => _message = context.t('ex_err_saved'));
            },
            child: Text(context.t('ex_save_err')),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.t('ex_close'))),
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
                    messenger.showSnackBar(SnackBar(content: Text(okMsg)));
                  }
                },
          child: Text(context.t('ex_import')),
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
