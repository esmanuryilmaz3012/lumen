/// Tablo dosyası okuma: CSV ve Excel (.xlsx), ADR-033.
///
/// Saf Dart; tarayıcıda ve testlerde aynı çalışır. Yalnızca hücre metni okunur:
/// formül, biçim ve gizli sayfa yok sayılır. `.xlsx` bir zip içinde XML'dir;
/// paylaşılan metinler ve ilk çalışma sayfası okunur.
library;

import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

/// Okunamayan dosya.
class TableFileError implements Exception {
  TableFileError(this.reason);
  final String reason;
  @override
  String toString() => 'TableFileError($reason)';
}

/// Dosyayı satırlara çevirir. Uzantıya bakılmaz; `.xlsx` zip imzasından tanınır.
List<List<String>> readTableFile(List<int> bytes) {
  if (bytes.length >= 4 &&
      bytes[0] == 0x50 &&
      bytes[1] == 0x4B &&
      bytes[2] == 0x03 &&
      bytes[3] == 0x04) {
    return readXlsx(bytes);
  }
  return parseCsv(decodeText(bytes));
}

/// UTF-8 (BOM'lu ya da değil); UTF-8 değilse Türkçe Windows kod sayfası
/// (Windows-1254), eski Excel'in "CSV" çıktısı.
String decodeText(List<int> bytes) {
  var b = bytes;
  if (b.length >= 3 && b[0] == 0xEF && b[1] == 0xBB && b[2] == 0xBF) {
    b = b.sublist(3);
  }
  try {
    return utf8.decode(b);
  } on FormatException {
    return String.fromCharCodes([for (final c in b) _cp1254[c] ?? c]);
  }
}

/// Windows-1254'ün Latin-1'den ayrılan Türkçe harfleri.
const _cp1254 = {
  0xD0: 0x011E, // Ğ
  0xDD: 0x0130, // İ
  0xDE: 0x015E, // Ş
  0xF0: 0x011F, // ğ
  0xFD: 0x0131, // ı
  0xFE: 0x015F, // ş
};

/// RFC 4180 CSV. Ayırıcı ilk satırdan seçilir: `;` (Türkçe Excel), sekme ya
/// da `,`. Tırnak içindeki ayırıcı ve satır sonu korunur. Boş satırlar atılır.
List<List<String>> parseCsv(String text) {
  final firstLine = text.split('\n').first;
  final sep = [
    ';',
    '\t',
    ',',
  ].reduce((a, b) => _count(firstLine, b) > _count(firstLine, a) ? b : a);
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < text.length; i++) {
    final ch = text[i];
    if (quoted) {
      if (ch == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"' && cell.isEmpty) {
      quoted = true;
    } else if (ch == sep) {
      row.add(cell.toString());
      cell.clear();
    } else if (ch == '\n' || ch == '\r') {
      if (ch == '\r' && i + 1 < text.length && text[i + 1] == '\n') i++;
      row.add(cell.toString());
      cell.clear();
      rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return [
    for (final r in rows)
      if (r.any((c) => c.trim().isNotEmpty)) [for (final c in r) c.trim()],
  ];
}

int _count(String s, String ch) => ch.allMatches(s).length;

/// En fazla bu kadar açılmış bayt okunur (sıkıştırma bombasına karşı).
const _maxXlsxBytes = 16 * 1024 * 1024;

/// `.xlsx` dosyasının ilk çalışma sayfası.
List<List<String>> readXlsx(List<int> bytes) {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } on Object {
    throw TableFileError('zip açılamadı');
  }
  String? read(String path) {
    final f = zip.findFile(path);
    if (f == null) return null;
    if (f.size > _maxXlsxBytes) throw TableFileError('dosya çok büyük');
    return utf8.decode(f.content);
  }

  XmlDocument parse(String text) {
    try {
      return XmlDocument.parse(text);
    } on XmlException {
      throw TableFileError('XML bozuk');
    }
  }

  final shared = <String>[];
  final sst = read('xl/sharedStrings.xml');
  if (sst != null) {
    for (final si in parse(sst).findAllElements('si')) {
      shared.add(si.findAllElements('t').map((t) => t.innerText).join());
    }
  }
  final sheetPath = _firstSheetPath(read, parse);
  final sheet = read(sheetPath);
  if (sheet == null) throw TableFileError('çalışma sayfası yok');

  final rows = <List<String>>[];
  for (final r in parse(sheet).findAllElements('row')) {
    final cells = <int, String>{};
    var next = 0;
    for (final c in r.findElements('c')) {
      final ref = c.getAttribute('r');
      final col = ref == null ? next : _columnIndex(ref);
      next = col + 1;
      final type = c.getAttribute('t');
      final v = c.getElement('v')?.innerText;
      final String text;
      switch (type) {
        case 's':
          final i = int.tryParse(v ?? '');
          text = i != null && i >= 0 && i < shared.length ? shared[i] : '';
        case 'inlineStr':
          text = c.findAllElements('t').map((t) => t.innerText).join();
        case 'b':
          text = v == '1' ? 'TRUE' : 'FALSE';
        default:
          text = _number(v ?? '');
      }
      cells[col] = text.trim();
    }
    if (cells.values.every((t) => t.isEmpty)) continue;
    final width = cells.keys.reduce((a, b) => a > b ? a : b) + 1;
    rows.add([for (var i = 0; i < width; i++) cells[i] ?? '']);
  }
  return rows;
}

/// Kayan nokta gürültüsünü temizler: `84.999999999` → `85`.
String _number(String v) {
  final d = double.tryParse(v);
  if (d == null) return v;
  final rounded = double.parse(d.toStringAsFixed(6));
  return rounded == rounded.roundToDouble()
      ? rounded.toInt().toString()
      : rounded.toString();
}

/// `AB12` → 27.
int _columnIndex(String ref) {
  var n = 0;
  for (final u in ref.codeUnits) {
    if (u < 0x41 || u > 0x5A) break;
    n = n * 26 + (u - 0x40);
  }
  return n - 1;
}

String _firstSheetPath(
  String? Function(String) read,
  XmlDocument Function(String) parse,
) {
  const fallback = 'xl/worksheets/sheet1.xml';
  final wb = read('xl/workbook.xml');
  final rels = read('xl/_rels/workbook.xml.rels');
  if (wb == null || rels == null) return fallback;
  final first = parse(wb).findAllElements('sheet').firstOrNull;
  final rid = first?.attributes
      .where((a) => a.name.local == 'id')
      .firstOrNull
      ?.value;
  if (rid == null) return fallback;
  for (final rel in parse(rels).findAllElements('Relationship')) {
    if (rel.getAttribute('Id') != rid) continue;
    final target = rel.getAttribute('Target') ?? '';
    if (target.startsWith('/')) return target.substring(1);
    return 'xl/$target';
  }
  return fallback;
}
