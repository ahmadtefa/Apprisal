import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Cell look: 0 plain (right), 1 header (bold, filled), 2 number (left), 3 percent 0.0%.
class XCell {
  const XCell.text(this.text, {this.style = 0})
      : number = null,
        formula = null,
        cached = null;
  const XCell.number(this.number, {this.style = 2})
      : text = null,
        formula = null,
        cached = null;

  /// A live formula (without the leading =) with the value it computes now,
  /// so viewers that do not recalculate still show a figure.
  const XCell.formula(this.formula, this.cached, {this.style = 2})
      : text = null,
        number = null;

  final String? text;
  final num? number;
  final String? formula;
  final Object? cached;
  final int style;
}

class XSheet {
  XSheet(this.name, {this.widths = const [], this.freezeHeader = true});

  final String name;
  final List<double> widths;
  final bool freezeHeader;
  final Map<String, XCell> cells = {};

  static String ref(int col, int row) {
    var c = col;
    var s = '';
    do {
      s = String.fromCharCode(65 + c % 26) + s;
      c = c ~/ 26 - 1;
    } while (c >= 0);
    return '$s${row + 1}';
  }

  void put(int col, int row, XCell cell) => cells[ref(col, row)] = cell;
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '');

(int, int) _rc(String ref) {
  final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(ref)!;
  var col = 0;
  for (final ch in m.group(1)!.codeUnits) {
    col = col * 26 + (ch - 64);
  }
  return (int.parse(m.group(2)!), col);
}

String _sheetXml(XSheet s) {
  final keys = s.cells.keys.toList()
    ..sort((a, b) {
      final x = _rc(a), y = _rc(b);
      return x.$1 != y.$1 ? x.$1.compareTo(y.$1) : x.$2.compareTo(y.$2);
    });
  final b = StringBuffer('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
      '<sheetViews><sheetView rightToLeft="1" workbookViewId="0">');
  if (s.freezeHeader) {
    b.write('<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>');
  }
  b.write('</sheetView></sheetViews><sheetFormatPr defaultRowHeight="15"/>');
  if (s.widths.isNotEmpty) {
    b.write('<cols>');
    for (var i = 0; i < s.widths.length; i++) {
      b.write('<col min="${i + 1}" max="${i + 1}" width="${s.widths[i]}" customWidth="1"/>');
    }
    b.write('</cols>');
  }
  b.write('<sheetData>');
  int? openRow;
  for (final k in keys) {
    final row = _rc(k).$1;
    if (row != openRow) {
      if (openRow != null) b.write('</row>');
      b.write('<row r="$row">');
      openRow = row;
    }
    final c = s.cells[k]!;
    if (c.formula != null) {
      final v = c.cached;
      if (v is String) {
        b.write('<c r="$k" s="${c.style}" t="str"><f>${_esc(c.formula!)}</f><v>${_esc(v)}</v></c>');
      } else {
        b.write('<c r="$k" s="${c.style}"><f>${_esc(c.formula!)}</f>${v == null ? '' : '<v>$v</v>'}</c>');
      }
    } else if (c.number != null) {
      b.write('<c r="$k" s="${c.style}"><v>${c.number}</v></c>');
    } else {
      b.write('<c r="$k" s="${c.style}" t="inlineStr"><is><t xml:space="preserve">${_esc(c.text ?? '')}</t></is></c>');
    }
  }
  if (openRow != null) b.write('</row>');
  b.write('</sheetData></worksheet>');
  return b.toString();
}

const String _styles = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
    '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<numFmts count="1"><numFmt numFmtId="164" formatCode="0.0%"/></numFmts>'
    '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font><font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
    '<fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FFDCEAF0"/><bgColor indexed="64"/></patternFill></fill></fills>'
    '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="4">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment horizontal="right"/></xf>'
    '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1" applyAlignment="1"><alignment horizontal="right"/></xf>'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0" applyAlignment="1"><alignment horizontal="left"/></xf>'
    '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyAlignment="1"><alignment horizontal="left"/></xf>'
    '</cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>';

/// A real .xlsx (zip of XML) with right-to-left sheets, frozen header row,
/// live formulas and cached values. Opens in Excel, Numbers, Google Sheets.
Uint8List buildXlsx(List<XSheet> sheets) {
  final a = Archive();
  void add(String name, String content) {
    final bytes = utf8.encode(content);
    a.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  final ct = StringBuffer('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>');
  final wb = StringBuffer('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>');
  final rels = StringBuffer('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">');
  for (var i = 0; i < sheets.length; i++) {
    final n = i + 1;
    ct.write('<Override PartName="/xl/worksheets/sheet$n.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>');
    wb.write('<sheet name="${_esc(sheets[i].name)}" sheetId="$n" r:id="rId$n"/>');
    rels.write('<Relationship Id="rId$n" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$n.xml"/>');
    add('xl/worksheets/sheet$n.xml', _sheetXml(sheets[i]));
  }
  final sn = sheets.length + 1;
  rels.write('<Relationship Id="rId$sn" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>');
  wb.write('</sheets><calcPr fullCalcOnLoad="1"/></workbook>');
  ct.write('</Types>');
  add('[Content_Types].xml', ct.toString());
  add('_rels/.rels',
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>');
  add('xl/workbook.xml', wb.toString());
  add('xl/_rels/workbook.xml.rels', rels.toString());
  add('xl/styles.xml', _styles);
  final out = ZipEncoder().encode(a);
  return Uint8List.fromList(out);
}
