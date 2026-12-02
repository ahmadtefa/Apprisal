import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/store.dart';
import '../i18n.dart';
import '../security/pin.dart';
import '../ui.dart' hide normalizeDigits;

/// Asks for a new PIN twice and saves it for [repId], or for the manager when
/// [repId] is null. The PIN is only typed here, never shown back.
Future<void> askNewPin(BuildContext context, Store store, {String? repId, required String title}) async {
  final a = TextEditingController();
  final b = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            key: const Key('pin-new'),
            controller: a,
            obscureText: true,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [LengthLimitingTextInputFormatter(pinLength)],
            decoration: InputDecoration(labelText: ctx.t('pin.new')),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('pin-again'),
            controller: b,
            obscureText: true,
            keyboardType: TextInputType.number,
            inputFormatters: [LengthLimitingTextInputFormatter(pinLength)],
            decoration: InputDecoration(labelText: ctx.t('pin.again')),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('common.cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('common.save'))),
      ],
    ),
  );
  final first = a.text;
  final second = b.text;
  a.dispose();
  b.dispose();
  if (ok != true || !context.mounted) return;
  if (normalizeDigits(first) != normalizeDigits(second)) {
    toast(context, context.t('pin.mismatch'), error: true);
    return;
  }
  final err = repId == null ? await store.setManagerPin(first) : await store.setRepPin(repId, first);
  if (!context.mounted) return;
  toast(context, err == null ? context.t('pin.saved') : context.t('pin.err.$err'), error: err != null);
}
