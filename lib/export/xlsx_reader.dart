import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// What a workbook holds, read as text: sheet name -> rows -> cells.
/// Every row has the same width (empty cells are ''), and the first row is row 1.
class XBook {
  XBook(this.sheets);

  final Map<String, List<List<String>>> sheets;

  List<List<String>>? sheet(String name) => sheets[name];
}

int _col(String ref) {
  var n = 0;
  for (final ch in ref.codeUnits) {
    if (ch >= 65 && ch <= 90) {
      n = n * 26 + (ch - 64);
    } else if (ch >= 97 && ch <= 122) {
      n = n * 26 + (ch - 96);
    } else {
      break;
    }
  }
  return n - 1;
}

int _row(String ref) => int.tryParse(ref.replaceAll(RegExp(r'[A-Za-z]'), '')) ?? 0;

String _textOf(XmlElement e) => e.findAllElements('t').map((t) => t.innerText).join();

/// Reads an .xlsx. Throws a FormatException with an Arabic message when the file is
/// not a workbook at all.
XBook readXlsx(Uint8List bytes) {
  Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException('الملف مش ملف Excel (xlsx) سليم.');
  }
  String? read(String name) {
    for (final f in zip.files) {
      if (f.isFile && f.name == name) return utf8.decode(f.content as List<int>);
    }
    return null;
  }

  final wbText = read('xl/workbook.xml');
  final relsText = read('xl/_rels/workbook.xml.rels');
  if (wbText == null || relsText == null) {
    throw const FormatException('الملف مش ملف Excel (xlsx) سليم.');
  }

  final shared = <String>[];
  final ss = read('xl/sharedStrings.xml');
  if (ss != null) {
    for (final si in XmlDocument.parse(ss).findAllElements('si')) {
      shared.add(_textOf(si));
    }
  }

  final targets = <String, String>{};
  for (final r in XmlDocument.parse(relsText).findAllElements('Relationship')) {
    final id = r.getAttribute('Id');
    final t = r.getAttribute('Target');
    if (id != null && t != null) targets[id] = t.startsWith('/') ? t.substring(1) : 'xl/$t';
  }

  final sheets = <String, List<List<String>>>{};
  for (final s in XmlDocument.parse(wbText).findAllElements('sheet')) {
    final name = s.getAttribute('name') ?? '';
    final rid = s.attributes.where((a) => a.name.local == 'id').map((a) => a.value).firstOrNull;
    final path = rid == null ? null : targets[rid];
    final text = path == null ? null : read(path);
    if (text == null) continue;
    final cells = <int, Map<int, String>>{};
    var maxCol = 0;
    var maxRow = 0;
    for (final c in XmlDocument.parse(text).findAllElements('c')) {
      final ref = c.getAttribute('r');
      if (ref == null) continue;
      final type = c.getAttribute('t');
      String value;
      if (type == 'inlineStr') {
        value = _textOf(c);
      } else {
        final v = c.getElement('v')?.innerText ?? '';
        if (type == 's') {
          final i = int.tryParse(v);
          value = i != null && i >= 0 && i < shared.length ? shared[i] : '';
        } else if (type == 'b') {
          value = v == '1' ? 'TRUE' : 'FALSE';
        } else {
          value = v;
        }
      }
      final r = _row(ref);
      final k = _col(ref);
      if (r <= 0 || k < 0) continue;
      cells.putIfAbsent(r, () => <int, String>{})[k] = value;
      if (k > maxCol) maxCol = k;
      if (r > maxRow) maxRow = r;
    }
    final rows = <List<String>>[];
    for (var r = 1; r <= maxRow; r++) {
      final m = cells[r];
      rows.add([for (var k = 0; k <= maxCol; k++) m?[k] ?? '']);
    }
    sheets[name] = rows;
  }
  return XBook(sheets);
}
