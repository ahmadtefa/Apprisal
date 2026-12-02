import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'i18n.dart';

/// One short message, the same shape everywhere.
void toast(BuildContext context, String message, {bool error = false}) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
      content: Text(message, textDirection: TextDirection.rtl),
      backgroundColor: error ? scheme.errorContainer : null,
      behavior: SnackBarBehavior.floating,
      duration: Duration(seconds: error ? 6 : 3),
    ));
}

Future<bool> confirm(BuildContext context, {required String title, required String body, String? ok, bool danger = false}) async {
  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(context.t('common.cancel'))),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error) : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(ok ?? context.t('common.confirm')),
        ),
      ],
    ),
  );
  return res == true;
}

/// Arabic-Indic digits typed on an Arabic keyboard become ordinary digits.
/// A comma is read as a decimal point, as it is written in Egypt.
String normalizeDigits(String input) {
  const arabic = '٠١٢٣٤٥٦٧٨٩';
  const persian = '۰۱۲۳۴۵۶۷۸۹';
  final out = StringBuffer();
  for (final ch in input.split('')) {
    final a = arabic.indexOf(ch);
    final p = persian.indexOf(ch);
    if (a >= 0) {
      out.write(a);
    } else if (p >= 0) {
      out.write(p);
    } else if (ch == '٫' || ch == ',') {
      out.write('.');
    } else {
      out.write(ch);
    }
  }
  return out.toString();
}

num? parseNumber(String input) {
  final t = normalizeDigits(input).trim();
  if (t.isEmpty) return null;
  return num.tryParse(t);
}

int? parseIntValue(String input) {
  final n = parseNumber(input);
  if (n == null) return null;
  return n.round();
}

/// A number field that only takes digits, and shows what it holds.
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.controller,
    this.enabled = true,
    this.hint,
    this.onChanged,
    this.width = 92,
    this.suffix,
    this.label,
  });

  final TextEditingController controller;
  final bool enabled;
  final String? hint;
  final ValueChanged<String>? onChanged;
  final double width;
  final String? suffix;
  final String? label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: TextField(
        controller: controller,
        enabled: enabled,
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩۰-۹.,٫]'))],
        decoration: InputDecoration(hintText: hint, labelText: label, suffixText: suffix),
        onChanged: onChanged,
      ),
    );
  }
}

String fmtPercent(num percent) => '${percent.toStringAsFixed(1)}%';

String fmtDate(DateTime? at) {
  if (at == null) return '';
  final two = (int v) => v.toString().padLeft(2, '0');
  return '${at.year}-${two(at.month)}-${two(at.day)} ${two(at.hour)}:${two(at.minute)}';
}

String fmtDay(DateTime at) {
  final two = (int v) => v.toString().padLeft(2, '0');
  return '${at.year}-${two(at.month)}-${two(at.day)}';
}

/// The name of quarter [q] (1 to 4) in the screen language.
String quarterName(BuildContext context, int q) => context.t('quarter.$q');

/// "Q2 / 2026" or "الربع 2 / 2026" in the screen language.
String quarterLabelOf(BuildContext context, int q, int y) => fill(context.t('quarter.label'), {'q': '$q', 'y': '$y'});

/// The display name of a rating band. The four standard bands are translated;
/// a band the manager renamed shows exactly as written.
String bandName(BuildContext context, String label) {
  switch (label) {
    case 'ممتاز':
      return context.t('band.excellent');
    case 'جيد':
      return context.t('band.good');
    case 'متوسط':
      return context.t('band.fair');
    case 'ضعيف':
      return context.t('band.weak');
    default:
      return label;
  }
}
